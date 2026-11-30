use std::collections::{HashMap, HashSet};

use remya_launcher_core::rank;
use serde_json::Value;

use super::MAX_FREQUENT_SITES;
use super::dto::{
    EntryKind, FaviconDto, FrequentSiteDto, IndexedRow, OpenEvent, OpenStats, RankedGroupEntry,
    RowDto, SearchSuggestionDto, SourceRefDto, SourceSummaryDto,
};
use super::util::{max_opt_i64, monogram_for};

pub(super) fn build_groups(
    pages: Vec<RowDto>,
    suggestions: Vec<SearchSuggestionDto>,
) -> Vec<Value> {
    vec![
        serde_json::json!({ "kind": "pages", "items": pages }),
        serde_json::json!({ "kind": "search", "items": suggestions }),
    ]
}

pub(super) fn compute_source_summary(pages: &[RankedGroupEntry]) -> Vec<SourceSummaryDto> {
    let mut counts: HashMap<String, (String, usize)> = HashMap::new();
    for entry in pages {
        let mut seen_browsers = HashSet::new();
        for (browser_id, label) in &entry.browser_labels {
            if seen_browsers.insert(browser_id.as_str()) {
                let slot = counts
                    .entry(browser_id.clone())
                    .or_insert_with(|| (label.clone(), 0));
                if slot.0.is_empty() && !label.is_empty() {
                    slot.0 = label.clone();
                }
                slot.1 += 1;
            }
        }
    }

    let mut summary: Vec<SourceSummaryDto> = counts
        .into_iter()
        .map(|(browser_id, (label, count))| SourceSummaryDto {
            label: if label.is_empty() {
                browser_id.clone()
            } else {
                label
            },
            browser_id,
            count,
        })
        .collect();

    summary.sort_by(|a, b| {
        b.count
            .cmp(&a.count)
            .then_with(|| a.browser_id.cmp(&b.browser_id))
    });
    summary
}

pub(super) fn compute_frequent_sites(
    rows: &[IndexedRow],
    pinned_rows: &[IndexedRow],
    open_stats: &HashMap<String, OpenStats>,
    now_ms: i64,
) -> Vec<FrequentSiteDto> {
    struct HostBucket<'a> {
        total_score: f64,
        best_row: &'a IndexedRow,
        best_row_score: f64,
        max_last_ms: Option<i64>,
        total_visits: i64,
        seen_urls: HashSet<&'a str>,
        sources: Vec<SourceRefDto>,
        seen_sources: HashSet<(&'a str, &'a str)>,
    }

    let bookmarked = bookmarked_urls(rows.iter().chain(pinned_rows));
    let mut out = Vec::with_capacity(MAX_FREQUENT_SITES);
    let mut pinned_urls: HashSet<&str> = HashSet::new();
    let mut pinned_hosts: HashSet<&str> = HashSet::new();

    for pinned in pinned_rows {
        if out.len() >= MAX_FREQUENT_SITES {
            break;
        }
        if !pinned_urls.insert(pinned.normalized_url.as_str()) {
            continue;
        }
        pinned_hosts.insert(pinned.host.as_str());

        let mut total_visits: i64 = 0;
        let mut max_last_ms: Option<i64> = open_stats
            .get(&pinned.normalized_url)
            .and_then(|s| s.last_opened_ms);
        let mut sources = Vec::new();
        let mut seen_sources = HashSet::new();
        let mut seen_entry_ids = HashSet::new();
        let mut title = pinned.title.clone();
        let mut folder_path = pinned.folder_path.clone();

        for row in std::iter::once(pinned)
            .chain(pinned_rows.iter())
            .chain(rows.iter())
        {
            if row.normalized_url != pinned.normalized_url
                || !seen_entry_ids.insert(row.entry_id.as_str())
            {
                continue;
            }
            total_visits = total_visits.saturating_add(row.visited_count);
            max_last_ms = max_opt_i64(max_last_ms, row.last_visited_ms);
            if title.is_empty() && !row.title.is_empty() {
                title = row.title.clone();
            }
            if folder_path.is_empty() && !row.folder_path.is_empty() {
                folder_path = row.folder_path.clone();
            }
            if seen_sources.insert((row.browser_id.as_str(), row.profile_id.as_str())) {
                sources.push(SourceRefDto {
                    browser_id: row.browser_id.clone(),
                    profile_id: row.profile_id.clone(),
                });
            }
        }
        sources.sort_by(|a, b| {
            a.browser_id
                .cmp(&b.browser_id)
                .then_with(|| a.profile_id.cmp(&b.profile_id))
        });

        let display_title = if title.is_empty() {
            pinned.host.clone()
        } else {
            title
        };
        let fallback_text = monogram_for(&display_title, &pinned.host);
        out.push(FrequentSiteDto {
            entry_id: pinned.entry_id.clone(),
            title: display_title,
            url: pinned.normalized_url.clone(),
            representative_url: pinned.normalized_url.clone(),
            origin: pinned.origin.clone(),
            hostname: pinned.host.clone(),
            folder_path,
            sources,
            visited_count: total_visits,
            last_visited_ms: max_last_ms,
            bookmarked: bookmarked.contains(pinned.normalized_url.as_str()),
            score: 0.0,
            favicon: FaviconDto {
                status: "monogram",
                fallback_text,
            },
        });
    }

    if out.len() >= MAX_FREQUENT_SITES {
        return out;
    }

    let mut by_host: HashMap<&str, HostBucket<'_>> = HashMap::new();
    for row in rows {
        if pinned_hosts.contains(row.host.as_str()) {
            continue;
        }
        let stats = open_stats.get(&row.normalized_url);
        let has_activity = row.visited_count > 0
            || row.last_visited_ms.is_some()
            || stats.is_some_and(|s| !s.events.is_empty());
        if !has_activity {
            continue;
        }

        let row_score = compute_frecency_score(row, stats, now_ms);
        let eff_last = max_opt_i64(row.last_visited_ms, stats.and_then(|s| s.last_opened_ms));

        let bucket = by_host.entry(&row.host).or_insert_with(|| HostBucket {
            total_score: 0.0,
            best_row: row,
            best_row_score: f64::NEG_INFINITY,
            max_last_ms: None,
            total_visits: 0,
            seen_urls: HashSet::new(),
            sources: Vec::new(),
            seen_sources: HashSet::new(),
        });

        if bucket.seen_urls.insert(row.normalized_url.as_str()) {
            bucket.total_score += row_score;
        } else if row_score > bucket.best_row_score {
            bucket.total_score += (row_score - bucket.best_row_score).max(0.0);
        }
        bucket.total_visits = bucket.total_visits.saturating_add(row.visited_count);
        bucket.max_last_ms = max_opt_i64(bucket.max_last_ms, eff_last);
        if bucket
            .seen_sources
            .insert((row.browser_id.as_str(), row.profile_id.as_str()))
        {
            bucket.sources.push(SourceRefDto {
                browser_id: row.browser_id.clone(),
                profile_id: row.profile_id.clone(),
            });
        }

        let is_better_rep = (row_score, eff_last, std::cmp::Reverse(&row.normalized_url))
            > (
                bucket.best_row_score,
                bucket.max_last_ms,
                std::cmp::Reverse(&bucket.best_row.normalized_url),
            );
        if is_better_rep {
            bucket.best_row = row;
            bucket.best_row_score = row_score;
        }
    }

    let mut ranked: Vec<(&str, HostBucket<'_>)> = by_host.into_iter().collect();
    ranked.sort_by(|(host_a, a), (host_b, b)| {
        b.total_score
            .partial_cmp(&a.total_score)
            .unwrap_or(std::cmp::Ordering::Equal)
            .then_with(|| b.max_last_ms.cmp(&a.max_last_ms))
            .then_with(|| b.total_visits.cmp(&a.total_visits))
            .then_with(|| host_a.cmp(host_b))
    });

    let remaining = MAX_FREQUENT_SITES - out.len();
    out.extend(ranked.into_iter().take(remaining).map(|(_, mut bucket)| {
        bucket.sources.sort_by(|a, b| {
            a.browser_id
                .cmp(&b.browser_id)
                .then_with(|| a.profile_id.cmp(&b.profile_id))
        });
        let rep = bucket.best_row;
        let title = if rep.title.is_empty() {
            rep.host.clone()
        } else {
            rep.title.clone()
        };
        let fallback_text = monogram_for(&title, &rep.host);
        FrequentSiteDto {
            entry_id: rep.entry_id.clone(),
            title,
            url: rep.normalized_url.clone(),
            representative_url: rep.normalized_url.clone(),
            origin: rep.origin.clone(),
            hostname: rep.host.clone(),
            folder_path: rep.folder_path.clone(),
            sources: bucket.sources,
            visited_count: bucket.total_visits,
            last_visited_ms: bucket.max_last_ms,
            bookmarked: bookmarked.contains(rep.normalized_url.as_str()),
            score: 0.0,
            favicon: FaviconDto {
                status: "monogram",
                fallback_text,
            },
        }
    }));
    out
}

pub(super) fn compute_recent_items(
    rows: &[IndexedRow],
    open_stats: &HashMap<String, OpenStats>,
    limit: usize,
) -> Vec<RowDto> {
    struct RecentBucket<'a> {
        primary: &'a IndexedRow,
        last_ms: i64,
        total_visits: i64,
        sources: Vec<SourceRefDto>,
        seen_sources: HashSet<(&'a str, &'a str)>,
    }

    let bookmarked = bookmarked_urls(rows);
    let mut by_url: HashMap<&str, RecentBucket<'_>> = HashMap::new();
    for row in rows {
        let stats = open_stats.get(&row.normalized_url);
        let Some(eff_last) = max_opt_i64(row.last_visited_ms, stats.and_then(|s| s.last_opened_ms))
        else {
            continue;
        };

        let bucket = by_url
            .entry(row.normalized_url.as_str())
            .or_insert_with(|| RecentBucket {
                primary: row,
                last_ms: eff_last,
                total_visits: 0,
                sources: Vec::new(),
                seen_sources: HashSet::new(),
            });
        bucket.total_visits = bucket.total_visits.saturating_add(row.visited_count);
        if eff_last > bucket.last_ms
            || (eff_last == bucket.last_ms && row.kind == EntryKind::Bookmark)
        {
            bucket.last_ms = eff_last;
            bucket.primary = row;
        }
        if bucket
            .seen_sources
            .insert((row.browser_id.as_str(), row.profile_id.as_str()))
        {
            bucket.sources.push(SourceRefDto {
                browser_id: row.browser_id.clone(),
                profile_id: row.profile_id.clone(),
            });
        }
    }

    let mut list: Vec<RecentBucket<'_>> = by_url.into_values().collect();
    list.sort_by(|a, b| {
        b.last_ms
            .cmp(&a.last_ms)
            .then_with(|| b.total_visits.cmp(&a.total_visits))
            .then_with(|| a.primary.normalized_url.cmp(&b.primary.normalized_url))
            .then_with(|| a.primary.entry_id.cmp(&b.primary.entry_id))
    });

    list.into_iter()
        .take(limit)
        .map(|mut bucket| {
            bucket.sources.sort_by(|a, b| {
                a.browser_id
                    .cmp(&b.browser_id)
                    .then_with(|| a.profile_id.cmp(&b.profile_id))
            });
            let row = bucket.primary;
            let title = if row.title.is_empty() {
                row.host.clone()
            } else {
                row.title.clone()
            };
            let fallback_text = monogram_for(&title, &row.host);
            RowDto {
                entry_id: row.entry_id.clone(),
                title,
                url: row.normalized_url.clone(),
                hostname: row.host.clone(),
                folder_path: row.folder_path.clone(),
                sources: bucket.sources,
                visited_count: bucket.total_visits,
                last_visited_ms: Some(bucket.last_ms),
                bookmarked: bookmarked.contains(row.normalized_url.as_str()),
                score: 0.0,
                favicon: FaviconDto {
                    status: "monogram",
                    fallback_text,
                },
            }
        })
        .collect()
}

pub(super) fn age_secs(now_ms: i64, used_ms: i64) -> f64 {
    now_ms.saturating_sub(used_ms) as f64 / 1000.0
}

pub(super) fn frecency<'a>(
    visited_count: i64,
    last_visited_ms: Option<i64>,
    bookmarked: bool,
    events: impl IntoIterator<Item = &'a OpenEvent>,
    now_ms: i64,
) -> f64 {
    let visits = last_visited_ms.map_or(0.0, |last| {
        visited_count.min(50) as f64
            * rank::decay(age_secs(now_ms, last), rank::HABIT_HALF_LIFE_DAYS)
    });
    let opens = rank::frecency(
        events
            .into_iter()
            .map(|event| age_secs(now_ms, event.opened_ms)),
    );
    visits + 3.0 * opens + if bookmarked { 2.0 } else { 0.0 }
}

pub(super) fn compute_frecency_score(
    row: &IndexedRow,
    open_stats: Option<&OpenStats>,
    now_ms: i64,
) -> f64 {
    frecency(
        row.visited_count,
        row.last_visited_ms,
        row.kind == EntryKind::Bookmark,
        open_stats.into_iter().flat_map(|stats| &stats.events),
        now_ms,
    )
}

fn bookmarked_urls<'a>(rows: impl IntoIterator<Item = &'a IndexedRow>) -> HashSet<&'a str> {
    rows.into_iter()
        .filter(|row| row.kind == EntryKind::Bookmark)
        .map(|row| row.normalized_url.as_str())
        .collect()
}
