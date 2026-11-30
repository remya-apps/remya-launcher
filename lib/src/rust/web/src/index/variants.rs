use std::collections::{HashMap, HashSet};

use remya_launcher_core::{rank, text::Query};
use url::{Url, form_urlencoded};

use super::dto::{
    EntryKind, FaviconDto, IndexedRow, OpenEvent, OpenStats, RankedGroupEntry, RowDto, SourceRefDto,
};
use super::engines::is_results_page;
use super::matching::match_quality;
use super::ranking::{age_secs, compute_frecency_score, frecency};
use super::util::monogram_for;

pub(super) fn rank_pages(
    rows: impl IntoIterator<Item = IndexedRow>,
    query: &Query,
    full_url: bool,
    open_stats: &HashMap<String, OpenStats>,
    pins: &HashSet<&str>,
    now_ms: i64,
) -> Vec<RankedGroupEntry> {
    let mut by_key: HashMap<String, Vec<Candidate>> = HashMap::new();
    for row in rows {
        let Ok(url) = Url::parse(&row.normalized_url) else {
            continue;
        };
        let results = is_results_page(&url);
        let penalty = if results.is_some() { 0.5 } else { 1.0 };
        let quality = match_quality(&row, &url, query, full_url) * penalty;
        let (key, clean_url) = variant(&url, results);
        by_key.entry(key).or_default().push(Candidate {
            row,
            quality,
            clean_url,
        });
    }

    let mut variant_events: HashMap<String, Vec<&OpenEvent>> = HashMap::new();
    for (raw_url, stats) in open_stats {
        let Ok(url) = Url::parse(raw_url) else {
            continue;
        };
        let (key, _) = variant(&url, is_results_page(&url));
        if by_key.contains_key(&key) {
            variant_events.entry(key).or_default().extend(&stats.events);
        }
    }
    for events in variant_events.values_mut() {
        events.sort_unstable_by(|a, b| (a.opened_ms, &a.query).cmp(&(b.opened_ms, &b.query)));
    }

    let mut pinned_keys = HashSet::new();
    let mut merged: Vec<_> = by_key
        .into_iter()
        .filter_map(|(key, group)| {
            let quality = group.iter().map(|item| item.quality).fold(0.0, f64::max);
            if quality == 0.0 {
                return None;
            }
            let events = variant_events.get(&key).map_or(&[][..], Vec::as_slice);
            let affinity = rank::affinity(
                events
                    .iter()
                    .map(|event| (event.query.as_str(), age_secs(now_ms, event.opened_ms))),
                query,
            );
            let pinned = group
                .iter()
                .any(|item| pins.contains(item.row.entry_id.as_str()));
            if !full_url && pinned {
                pinned_keys.insert(key.clone());
            }
            let mut page = merge(key, group, |item| {
                page_score(
                    item.quality,
                    compute_frecency_score(
                        &item.row,
                        open_stats.get(&item.row.normalized_url),
                        now_ms,
                    ),
                    pins.contains(item.row.entry_id.as_str()),
                    affinity,
                )
            });
            let row = &mut page.row;
            row.score = page_score(
                quality,
                frecency(
                    row.visited_count,
                    row.last_visited_ms,
                    row.bookmarked,
                    events.iter().copied(),
                    now_ms,
                ),
                pinned,
                affinity,
            );
            Some(page)
        })
        .collect();
    sort_pages(&mut merged);
    if !full_url {
        let mut seen = HashSet::new();
        merged.retain(|page| {
            let row = &page.row;
            if page.key.starts_with("engine:") || row.title.is_empty() || row.title == row.hostname
            {
                return true;
            }
            let Ok(url) = Url::parse(&row.url) else {
                return true;
            };
            let (host, path, fragment) = variant_parts(&url);
            let first = seen.insert((
                host.to_owned(),
                path.to_owned(),
                fragment.map(str::to_owned),
                row.title.to_lowercase(),
            ));
            first || row.bookmarked || pinned_keys.contains(&page.key)
        });
    }
    merged
}

pub(super) fn fill_pages(
    rows: impl IntoIterator<Item = IndexedRow>,
    existing_keys: &HashSet<&str>,
    need: usize,
) -> Vec<RankedGroupEntry> {
    let mut by_key: HashMap<String, Vec<Candidate>> = HashMap::new();
    for row in rows {
        let Ok(url) = Url::parse(&row.normalized_url) else {
            continue;
        };
        let (key, clean_url) = variant(&url, is_results_page(&url));
        if !existing_keys.contains(key.as_str()) {
            by_key.entry(key).or_default().push(Candidate {
                row,
                quality: 0.0,
                clean_url,
            });
        }
    }
    let mut merged: Vec<_> = by_key
        .into_iter()
        .map(|(key, group)| merge(key, group, |_| 0.0))
        .collect();
    sort_pages(&mut merged);
    merged.truncate(need);
    merged
}

struct Candidate {
    row: IndexedRow,
    quality: f64,
    clean_url: bool,
}

fn merge(
    key: String,
    mut group: Vec<Candidate>,
    own_score: impl Fn(&Candidate) -> f64,
) -> RankedGroupEntry {
    group.sort_by_cached_key(|item| {
        let row = &item.row;
        (
            std::cmp::Reverse(own_score(item).to_bits()),
            row.kind != EntryKind::Bookmark,
            !item.clean_url,
            std::cmp::Reverse(row.last_visited_ms),
            std::cmp::Reverse(row.visited_count),
            row.normalized_url.clone(),
            row.entry_id.clone(),
        )
    });
    let primary = &group[0].row;
    let mut sources = Vec::new();
    let mut seen_sources = HashSet::new();
    let mut browser_labels = Vec::new();
    let mut visits = HashMap::new();
    let mut last_visit = None;
    let mut bookmark = None;
    for item in &group {
        let row = &item.row;
        if row.kind == EntryKind::Bookmark {
            if bookmark.is_none_or(|current: &IndexedRow| current.folder_path.is_empty()) {
                bookmark = Some(row);
            }
        } else {
            let count = visits
                .entry((&row.normalized_url, &row.profile_id))
                .or_insert(0);
            *count = (*count).max(row.visited_count);
            last_visit = last_visit.max(row.last_visited_ms);
        }
        if seen_sources.insert((&row.browser_id, &row.profile_id)) {
            sources.push(SourceRefDto {
                browser_id: row.browser_id.clone(),
                profile_id: row.profile_id.clone(),
            });
            browser_labels.push((row.browser_id.clone(), row.browser_label.clone()));
        }
    }

    let visited_count = visits.into_values().fold(0i64, i64::saturating_add);
    let bookmarked = bookmark.is_some();
    let title = if primary.title.is_empty() {
        &primary.host
    } else {
        &primary.title
    };
    RankedGroupEntry {
        key,
        browser_labels,
        row: RowDto {
            entry_id: primary.entry_id.clone(),
            title: title.clone(),
            url: primary.normalized_url.clone(),
            hostname: primary.host.clone(),
            folder_path: bookmark
                .map(|row| row.folder_path.clone())
                .unwrap_or_default(),
            sources,
            visited_count,
            last_visited_ms: last_visit,
            bookmarked,
            score: 0.0,
            favicon: FaviconDto {
                status: "monogram",
                fallback_text: monogram_for(title, &primary.host),
            },
        },
    }
}

fn sort_pages(pages: &mut [RankedGroupEntry]) {
    pages.sort_by(|a, b| {
        let (a, b) = (&a.row, &b.row);
        b.score
            .total_cmp(&a.score)
            .then_with(|| b.last_visited_ms.cmp(&a.last_visited_ms))
            .then_with(|| b.visited_count.cmp(&a.visited_count))
            .then_with(|| a.url.cmp(&b.url))
            .then_with(|| a.entry_id.cmp(&b.entry_id))
    });
}

fn page_score(quality: f64, frecency: f64, pinned: bool, affinity: f64) -> f64 {
    rank::score(
        rank::Kind::Page,
        rank::Signals {
            quality,
            habit: rank::habit(rank::Kind::Page, frecency, pinned),
            affinity,
        },
    )
}

fn variant(url: &Url, results: Option<(&str, std::borrow::Cow<'_, str>)>) -> (String, bool) {
    let pairs = url
        .query()
        .unwrap_or_default()
        .split('&')
        .filter(|pair| !pair.is_empty());
    let mut significant = String::new();
    let mut clean = url.fragment().is_none();
    for pair in pairs {
        let tracking = form_urlencoded::parse(pair.as_bytes())
            .next()
            .is_some_and(|(name, _)| {
                let name = name.to_ascii_lowercase();
                name.starts_with("utm_") || matches!(name.as_str(), "gclid" | "fbclid" | "msclkid")
            });
        if tracking {
            clean = false;
        } else {
            significant.push(if significant.is_empty() { '?' } else { '&' });
            significant.push_str(pair);
        }
    }

    if let Some((engine, query)) = results {
        return (format!("engine:{engine}:{}", query.to_lowercase()), clean);
    }
    let (host, path, fragment) = variant_parts(url);
    let mut key = format!("{host}{path}{significant}");
    if let Some(fragment) = fragment {
        key.push('#');
        key.push_str(fragment);
    }
    (key, clean)
}

fn variant_parts(url: &Url) -> (&str, &str, Option<&str>) {
    let authority = &url[url::Position::BeforeHost..url::Position::AfterPort];
    let host = authority.strip_prefix("www.").unwrap_or(authority);
    let path = url.path().trim_end_matches('/');
    let fragment = url.fragment().filter(|value| value.starts_with(['/', '!']));
    (host, path, fragment)
}
