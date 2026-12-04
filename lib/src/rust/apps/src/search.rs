use std::cmp::Ordering;
use std::collections::{BTreeSet, HashMap};

use remya_launcher_core::{rank, text};

use crate::desktop::{DesktopCatalog, IndexedAction, IndexedApp, PinyinData, PinyinUnit};
use crate::hyprland::{HyprClient, match_windows};
use crate::protocol::{AppEntry, AppWindow, SearchData};
use crate::store::Store;

struct AppQuery {
    text: text::Query,
    compact: String,
    pinyin: String,
}

impl AppQuery {
    fn new(raw: &str, use_pinyin: bool) -> Self {
        let text = text::Query::new(raw);
        let compact = if text.tokens().len() > 1 {
            text.tokens().concat()
        } else {
            String::new()
        };
        let pinyin = if use_pinyin && text.phrase().is_ascii() {
            text.phrase()
                .chars()
                .filter(char::is_ascii_alphanumeric)
                .collect()
        } else {
            String::new()
        };
        Self {
            text,
            compact,
            pinyin,
        }
    }
}

struct MatchInfo<'a> {
    quality: f64,
    kind: &'static str,
    text: &'a str,
}

impl<'a> MatchInfo<'a> {
    fn consider(&mut self, quality: f64, kind: &'static str, text: &'a str) {
        if quality > self.quality {
            *self = Self {
                quality,
                kind,
                text,
            };
        }
    }
}

struct RankedCandidate<'a> {
    app: &'a IndexedApp,
    windows: Vec<AppWindow>,
    pinned: bool,
    hidden: bool,
    score: f64,
    matched: MatchInfo<'a>,
    action_id: Option<&'a str>,
}

pub fn run_search(
    catalog: &DesktopCatalog,
    store: &Store,
    clients: &[HyprClient],
    query: &str,
    now_secs: i64,
) -> SearchData {
    let use_pinyin = store.preferences().pinyin;
    let query = AppQuery::new(query, use_pinyin);
    let hidden_set = store.hidden_ids();
    let all_apps = catalog.apps();

    let total_visible = all_apps
        .iter()
        .filter(|app| !hidden_set.contains(&app.id))
        .count();

    let windows_by_app: HashMap<&str, Vec<AppWindow>> = all_apps
        .iter()
        .map(|app| {
            (
                app.id.as_str(),
                match_windows(app.startup_wm_class.as_deref(), &app.id, clients),
            )
        })
        .collect();

    if query.text.is_empty() {
        return empty_query_result(
            catalog,
            store,
            &hidden_set,
            &windows_by_app,
            total_visible,
            now_secs,
        );
    }

    let collect = |hidden| {
        collect_matches(
            all_apps,
            store,
            &windows_by_app,
            &hidden_set,
            hidden,
            &query,
            now_secs,
        )
    };
    let mut matches = collect(false);
    let hidden = if matches.is_empty() {
        matches = collect(true);
        !matches.is_empty()
    } else {
        false
    };
    sort_ranked(&mut matches);
    let apps: Vec<AppEntry> = matches.into_iter().map(into_app_entry).collect();
    SearchData {
        total: total_visible,
        matched: apps.len(),
        apps,
        frequent: Vec::new(),
        pinned: Vec::new(),
        packages: Vec::new(),
        hidden,
    }
}

pub fn list_hidden_apps(
    catalog: &DesktopCatalog,
    store: &Store,
    clients: &[HyprClient],
) -> Vec<AppEntry> {
    let hidden_set = store.hidden_ids();
    let mut apps: Vec<AppEntry> = catalog
        .apps()
        .iter()
        .filter(|app| hidden_set.contains(&app.id))
        .map(|app| {
            let windows = match_windows(app.startup_wm_class.as_deref(), &app.id, clients);
            build_plain_entry(app, windows, store.is_pinned(&app.id), true)
        })
        .collect();
    apps.sort_by(|a, b| {
        a.name
            .to_lowercase()
            .cmp(&b.name.to_lowercase())
            .then_with(|| a.id.cmp(&b.id))
    });
    apps
}

fn empty_query_result(
    catalog: &DesktopCatalog,
    store: &Store,
    hidden_set: &BTreeSet<String>,
    windows_by_app: &HashMap<&str, Vec<AppWindow>>,
    total_visible: usize,
    now_secs: i64,
) -> SearchData {
    let all_apps = catalog.apps();
    let visible: Vec<&IndexedApp> = all_apps
        .iter()
        .filter(|app| !hidden_set.contains(&app.id))
        .collect();

    let apps: Vec<AppEntry> = visible
        .iter()
        .map(|app| {
            build_plain_entry(
                app,
                windows_by_app
                    .get(app.id.as_str())
                    .cloned()
                    .unwrap_or_default(),
                store.is_pinned(&app.id),
                false,
            )
        })
        .collect();

    let mut freq_candidates: Vec<(&IndexedApp, f64, i64)> = visible
        .iter()
        .filter_map(|&app| {
            let score = store.frecency(&app.id, now_secs);
            if score > 0.0 {
                Some((app, score, store.last_used(&app.id, now_secs)))
            } else {
                None
            }
        })
        .collect();
    freq_candidates.sort_by(|a, b| {
        b.1.partial_cmp(&a.1)
            .unwrap_or(Ordering::Equal)
            .then_with(|| b.2.cmp(&a.2))
            .then_with(|| a.0.name_lower.cmp(&b.0.name_lower))
            .then_with(|| a.0.id.cmp(&b.0.id))
    });
    let frequent: Vec<AppEntry> = freq_candidates
        .into_iter()
        .take(6)
        .map(|(app, _, _)| {
            build_plain_entry(
                app,
                windows_by_app
                    .get(app.id.as_str())
                    .cloned()
                    .unwrap_or_default(),
                store.is_pinned(&app.id),
                false,
            )
        })
        .collect();

    let pinned: Vec<AppEntry> = store
        .pinned_ids()
        .iter()
        .filter(|id| !hidden_set.contains(id.as_str()))
        .filter_map(|id| catalog.get(id))
        .map(|app| {
            build_plain_entry(
                app,
                windows_by_app
                    .get(app.id.as_str())
                    .cloned()
                    .unwrap_or_default(),
                true,
                false,
            )
        })
        .collect();

    SearchData {
        total: total_visible,
        matched: apps.len(),
        apps,
        frequent,
        pinned,
        packages: Vec::new(),
        hidden: false,
    }
}

fn collect_matches<'a>(
    apps: &'a [IndexedApp],
    store: &Store,
    windows_by_app: &HashMap<&str, Vec<AppWindow>>,
    hidden_set: &BTreeSet<String>,
    want_hidden: bool,
    query: &AppQuery,
    now_secs: i64,
) -> Vec<RankedCandidate<'a>> {
    let apps = apps
        .iter()
        .filter(|app| hidden_set.contains(&app.id) == want_hidden);
    let candidate = |app: &'a IndexedApp, matched: MatchInfo<'a>, action_id, affinity| {
        let pinned = store.is_pinned(&app.id);
        let habit = rank::habit(rank::Kind::App, store.frecency(&app.id, now_secs), pinned);
        RankedCandidate {
            app,
            windows: windows_by_app
                .get(app.id.as_str())
                .cloned()
                .unwrap_or_default(),
            pinned,
            hidden: want_hidden,
            score: rank::score(
                rank::Kind::App,
                rank::Signals {
                    quality: matched.quality,
                    habit,
                    affinity,
                },
            ),
            matched,
            action_id,
        }
    };

    let mut results: Vec<_> = apps
        .clone()
        .filter_map(|app| {
            let matched = match_app(app, query);
            (matched.quality > 0.0).then(|| {
                let affinity = store.affinity(&query.text, &app.id, now_secs);
                candidate(app, matched, None, affinity)
            })
        })
        .collect();

    let tokens = query.text.tokens();
    if tokens.len() < 2 {
        return results;
    }
    let mut action_apps: Vec<_> = apps
        .filter(|app| !app.actions.is_empty())
        .map(|app| (app, HashMap::<&str, MatchInfo<'_>>::new()))
        .collect();
    if action_apps.is_empty() {
        return results;
    }
    let use_pinyin = store.preferences().pinyin;
    for split in 1..tokens.len() {
        let app_query = AppQuery::new(&tokens[..split].join(" "), use_pinyin);
        let action_query = AppQuery::new(&tokens[split..].join(" "), use_pinyin);
        for (app, best_by_action) in &mut action_apps {
            let app_quality = match_app_name(app, &app_query).quality.max(
                pinyin_quality(&app.name_pinyin, &app_query.pinyin)
                    .max(pinyin_quality(&app.english_pinyin, &app_query.pinyin)),
            );
            if app_quality == 0.0 {
                continue;
            }
            for action in &app.actions {
                let action_quality = match_action(action, &action_query);
                if action_quality > 0.0 {
                    let quality = (app_quality + action_quality) / 2.0 * 0.97;
                    best_by_action
                        .entry(&action.id)
                        .and_modify(|m| m.consider(quality, "action", &action.name))
                        .or_insert(MatchInfo {
                            quality,
                            kind: "action",
                            text: &action.name,
                        });
                }
            }
        }
    }
    for (app, best_by_action) in action_apps {
        for (id, matched) in best_by_action {
            results.push(candidate(app, matched, Some(id), 0.0));
        }
    }
    results
}

fn sort_ranked(items: &mut [RankedCandidate<'_>]) {
    items.sort_by(|a, b| {
        b.score
            .total_cmp(&a.score)
            .then_with(|| b.action_id.is_none().cmp(&a.action_id.is_none()))
            .then_with(|| a.app.name_lower.cmp(&b.app.name_lower))
            .then_with(|| a.app.id.cmp(&b.app.id))
            .then_with(|| a.action_id.cmp(&b.action_id))
    });
}

fn match_app_name<'a>(app: &'a IndexedApp, query: &AppQuery) -> MatchInfo<'a> {
    let mut matched = MatchInfo {
        quality: text::best(&[(&app.name_field, 1.0)], &query.text),
        kind: "name",
        text: &app.name,
    };
    if app.english_name != app.name {
        let quality = text::best(&[(&app.english_name_field, 0.98)], &query.text);
        matched.consider(quality, "name", &app.english_name);
    }
    matched.consider(
        literal_best(&app.exec_field, query),
        "name",
        &app.exec_basename,
    );
    matched.consider(literal_best(&app.desktop_id_field, query), "name", &app.id);
    matched
}

fn match_app<'a>(app: &'a IndexedApp, query: &AppQuery) -> MatchInfo<'a> {
    let mut matched = match_app_name(app, query);
    let generic = text::best(&[(&app.generic_name_field, 0.65)], &query.text);
    matched.consider(generic, "kind", &app.generic_name);
    for (keyword, field) in &app.keywords {
        let quality = text::best(&[(field, 0.60)], &query.text);
        matched.consider(quality, "keyword", keyword);
    }
    if query.text.phrase().chars().count() >= 3 {
        let quality = text::best(&[(&app.comment_field, 0.40)], &query.text);
        matched.consider(quality, "comment", &app.comment);
    }
    matched.consider(
        pinyin_quality(&app.name_pinyin, &query.pinyin),
        "name",
        &app.name,
    );
    matched.consider(
        pinyin_quality(&app.english_pinyin, &query.pinyin),
        "name",
        &app.english_name,
    );

    // Phrase and compact matches already competed as single-field matches.
    let combined = token_quality(&query.text, |token| {
        let mut best = text::quality(&app.name_field, token);
        if app.english_name != app.name {
            best = best.max(0.98 * text::quality(&app.english_name_field, token));
        }
        best = best
            .max(literal_quality(&app.exec_field, token))
            .max(literal_quality(&app.desktop_id_field, token))
            .max(0.65 * text::quality(&app.generic_name_field, token));
        for (_, field) in &app.keywords {
            best = best.max(0.60 * text::quality(field, token));
        }
        best
    });
    matched.consider(combined, "name", &app.name);
    matched
}

fn literal_quality(field: &text::Field, needle: &str) -> f64 {
    if field.as_str().contains(needle) {
        0.75 * text::quality(field, needle)
    } else {
        0.0
    }
}

fn literal_best(field: &text::Field, query: &AppQuery) -> f64 {
    literal_quality(field, query.text.phrase())
        .max(0.95 * literal_quality(field, &query.compact))
        .max(token_quality(&query.text, |token| {
            literal_quality(field, token)
        }))
}

fn token_quality(query: &text::Query, mut quality: impl FnMut(&str) -> f64) -> f64 {
    let tokens = query.tokens();
    if tokens.len() < 2 {
        return 0.0;
    }
    let mut total = 0.0;
    for token in tokens {
        let value = quality(token);
        if value == 0.0 {
            return 0.0;
        }
        total += value;
    }
    0.95 * (total / tokens.len() as f64)
}

fn match_action(action: &IndexedAction, query: &AppQuery) -> f64 {
    text::best(&[(&action.name_field, 1.0)], &query.text)
        .max(pinyin_quality(&action.pinyin, &query.pinyin))
}

fn pinyin_quality(data: &PinyinData, query: &str) -> f64 {
    if match_pinyin_full(data, query) {
        0.88
    } else if match_pinyin_initials(data, query) {
        0.70
    } else {
        0.0
    }
}

fn match_pinyin_full(data: &PinyinData, query: &str) -> bool {
    if data.units.is_empty() || query.is_empty() {
        return false;
    }
    fn dfs(units: &[PinyinUnit], ui: usize, rem: &str) -> bool {
        if rem.is_empty() {
            return true;
        }
        if ui >= units.len() {
            return false;
        }
        match &units[ui] {
            PinyinUnit::Ascii(ch) => {
                if let Some(rest) = rem.strip_prefix(*ch) {
                    dfs(units, ui + 1, rest)
                } else {
                    false
                }
            }
            PinyinUnit::Hanzi(readings) => {
                for &reading in readings {
                    if let Some(rest) = rem.strip_prefix(reading) {
                        if dfs(units, ui + 1, rest) {
                            return true;
                        }
                    } else if reading.starts_with(rem) {
                        return true;
                    }
                }
                false
            }
        }
    }
    dfs(&data.units, 0, query)
}

fn match_pinyin_initials(data: &PinyinData, query: &str) -> bool {
    if data.units.is_empty() || query.is_empty() {
        return false;
    }
    let q: Vec<u8> = query.bytes().collect();
    // Allow prefix match of initials starting at unit 0, or matching initials at any start.
    fn dfs(units: &[PinyinUnit], ui: usize, qi: usize, q: &[u8]) -> bool {
        if qi == q.len() {
            return true;
        }
        if ui >= units.len() {
            return false;
        }
        let target = q[qi];
        match &units[ui] {
            PinyinUnit::Ascii(ch) => {
                if *ch as u8 == target && dfs(units, ui + 1, qi + 1, q) {
                    return true;
                }
            }
            PinyinUnit::Hanzi(readings) => {
                if readings
                    .iter()
                    .any(|r| r.as_bytes().first().copied() == Some(target))
                    && dfs(units, ui + 1, qi + 1, q)
                {
                    return true;
                }
            }
        }
        false
    }
    for start in 0..data.units.len() {
        if dfs(&data.units, start, 0, &q) {
            return true;
        }
    }
    false
}

fn build_plain_entry(
    app: &IndexedApp,
    windows: Vec<AppWindow>,
    pinned: bool,
    hidden: bool,
) -> AppEntry {
    AppEntry {
        id: app.id.clone(),
        name: app.name.clone(),
        description: app.description.clone(),
        icon: app.icon.clone(),
        source: app.source.clone(),
        terminal: app.terminal,
        windows,
        actions: app.desktop_actions(),
        match_kind: None,
        match_text: None,
        action_id: None,
        score: 0.0,
        pinned,
        hidden,
    }
}

fn into_app_entry(c: RankedCandidate<'_>) -> AppEntry {
    AppEntry {
        id: c.app.id.clone(),
        name: c.app.name.clone(),
        description: c.app.description.clone(),
        icon: c.app.icon.clone(),
        source: c.app.source.clone(),
        terminal: c.app.terminal,
        windows: c.windows,
        actions: c.app.desktop_actions(),
        match_kind: Some(c.matched.kind.to_owned()),
        match_text: Some(c.matched.text.to_owned()),
        action_id: c.action_id.map(str::to_owned),
        score: c.score,
        pinned: c.pinned,
        hidden: c.hidden,
    }
}
