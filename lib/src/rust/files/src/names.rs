use super::{Results, Scan};
use crate::history::{self, Snapshot};
use crate::model::{Entry, hidden_name, place_paths};
use ignore::WalkState;
use remya_launcher_core::{rank, text};
use serde_json::{Value, json};
use std::cmp::Ordering as Cmp;
use std::collections::{HashMap, HashSet};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, AtomicUsize, Ordering::Relaxed};
use std::sync::{Condvar, Mutex};
use std::thread;
use std::time::{Duration, Instant};

const VISIT_LIMIT: usize = 1_000_000;

struct Key {
    score: f64,
    depth: usize,
    name_len: usize,
    path: PathBuf,
}

impl Key {
    fn compare(&self, other: &Self) -> Cmp {
        other
            .score
            .total_cmp(&self.score)
            .then_with(|| self.depth.cmp(&other.depth))
            .then_with(|| self.name_len.cmp(&other.name_len))
            .then_with(|| self.path.cmp(&other.path))
    }
}

struct Ranking<'a> {
    history: &'a Snapshot,
    pinned: HashSet<&'a Path>,
    query: text::Query,
    picks: HashMap<&'a Path, Vec<(&'a str, f64)>>,
}

impl<'a> Ranking<'a> {
    fn new(history: &'a Snapshot, query: &str) -> Self {
        let now = history::now();
        let mut picks: HashMap<&Path, Vec<_>> = HashMap::new();
        for (path, query, stamp) in &history.picks {
            picks
                .entry(path)
                .or_default()
                .push((query.as_str(), now.saturating_sub(*stamp) as f64));
        }
        Self {
            history,
            pinned: history.pinned.iter().map(PathBuf::as_path).collect(),
            query: text::Query::new(query),
            picks,
        }
    }

    fn frecency(&self, path: &Path) -> f64 {
        self.history.scores.get(path).copied().unwrap_or_default()
    }

    fn score(&self, path: &Path, quality: f64, frecency: f64) -> f64 {
        let ancestor = path
            .ancestors()
            .skip(1)
            .take(4)
            .find_map(|ancestor| {
                self.history
                    .scores
                    .get(ancestor)
                    .filter(|_| ancestor.is_dir())
                    .copied()
            })
            .unwrap_or_default();
        let habit = rank::habit(rank::Kind::File, frecency, self.pinned.contains(path))
            .max(0.4 * rank::habit(rank::Kind::File, ancestor, false));
        let affinity = rank::affinity(
            self.picks.get(path).into_iter().flatten().copied(),
            &self.query,
        );
        rank::score(
            rank::Kind::File,
            rank::Signals {
                quality,
                habit,
                affinity,
            },
        )
    }
}

struct Seed<'a> {
    key: Key,
    quality: f64,
    frecency: f64,
    place: Option<&'a Option<String>>,
}

fn seeds(
    scan: &Scan<'_>,
    roots: &[PathBuf],
    scope: Option<&Path>,
    ranking: &Ranking<'_>,
    result: &mut Results,
) -> (Vec<(Key, Entry)>, HashSet<PathBuf>) {
    let history = ranking.history;
    let recent: HashSet<_> = history.recent.iter().map(PathBuf::as_path).collect();
    let places: HashMap<_, _> = place_paths(&scan.policy).into_iter().collect();
    let candidates: HashSet<_> = history
        .scores
        .keys()
        .map(PathBuf::as_path)
        .chain(ranking.pinned.iter().copied())
        .chain(recent.iter().copied())
        .chain(ranking.picks.keys().copied())
        .chain(places.keys().map(PathBuf::as_path))
        .collect();
    let mut canonical = HashMap::<PathBuf, Seed<'_>>::new();
    for path in candidates {
        if scan.budget.cancelled.load(Relaxed) {
            break;
        }
        if !scan.allows(path) {
            continue;
        }
        let relative = roots
            .iter()
            .rev()
            .find_map(|root| path.strip_prefix(root).ok())
            .or_else(|| scope.and_then(|root| path.strip_prefix(root).ok()));
        if scope.is_some() && (roots.is_empty() || relative.is_none()) {
            continue;
        }
        let home_relative = path.strip_prefix(&scan.policy.home).unwrap_or(path);
        let hidden = home_relative
            .components()
            .any(|part| hidden_name(part.as_os_str()));
        if hidden && scan.query.hidden == Some(false) {
            continue;
        }
        let relative = relative.unwrap_or(home_relative);
        let parent = relative.parent().unwrap_or(Path::new("")).to_string_lossy();
        let name = path
            .file_name()
            .unwrap_or(path.as_os_str())
            .to_string_lossy();
        let path_quality = scan.query.quality(&name, &parent);
        let mut place = places.get(path);
        let quality = place
            .and_then(|label| label.as_deref())
            .map_or(path_quality, |label| {
                path_quality.max(scan.query.quality(label, &parent))
            });
        if quality == 0.0 {
            continue;
        }
        let Ok(resolved) = path.canonicalize() else {
            continue;
        };
        if !scan.policy.visible_path(&resolved)
            || (scope.is_some() && !roots.iter().any(|root| resolved.starts_with(root)))
        {
            continue;
        }
        let visited = history.scores.contains_key(path)
            || ranking.pinned.contains(path)
            || recent.contains(path)
            || ranking.picks.contains_key(path);
        let xbel_only = recent.contains(path)
            && !history.external.contains(path)
            && !ranking.pinned.contains(path)
            && !ranking.picks.contains_key(path);
        let mut quality = quality;
        if place.is_some() && !resolved.is_dir() {
            if !visited || path_quality == 0.0 {
                continue;
            }
            place = None;
            quality = path_quality;
        }
        if hidden && !scan.hidden && xbel_only && !resolved.is_dir() {
            continue;
        }

        let frecency = ranking.frecency(path);
        let seed = Seed {
            key: Key {
                score: ranking.score(path, quality, frecency),
                depth: relative.components().count(),
                name_len: place
                    .and_then(|label| label.as_deref())
                    .unwrap_or(&name)
                    .len(),
                path: path.to_owned(),
            },
            quality,
            frecency,
            place,
        };
        use std::collections::hash_map::Entry;
        match canonical.entry(resolved) {
            Entry::Vacant(slot) => {
                slot.insert(seed);
            }
            Entry::Occupied(mut slot) => {
                let best = slot.get_mut();
                let frecency = best.frecency.max(seed.frecency);
                if seed.key.compare(&best.key).is_lt() {
                    *best = seed;
                }
                // Compare aliases using their own scores, then apply the largest weight.
                best.frecency = frecency;
            }
        }
    }
    let mut candidates: Vec<_> = canonical.into_iter().collect();
    for (_, seed) in &mut candidates {
        if seed.frecency > ranking.frecency(&seed.key.path) {
            seed.key.score = ranking.score(&seed.key.path, seed.quality, seed.frecency);
        }
    }
    candidates.sort_unstable_by(|(_, a), (_, b)| a.key.compare(&b.key));
    let mut ranked = Vec::new();
    let mut seen = HashSet::new();
    for (resolved, seed) in candidates {
        if scan.budget.cancelled.load(Relaxed) {
            break;
        }
        let path = &seed.key.path;
        let pinned = ranking.pinned.contains(path.as_path());
        let group = if pinned {
            "pinned"
        } else if recent.contains(path.as_path()) {
            "recent"
        } else if seed.place.is_some() {
            "places"
        } else {
            "results"
        };
        if let Some(mut entry) = Entry::new(path, &scan.policy, group)
            && scan.query.accepts(&entry)
        {
            result.matched += 1;
            seen.insert(resolved);
            seen.insert(path.clone());
            if ranked.len() == scan.limit {
                break;
            }
            entry.score = seed.key.score;
            entry.pinned = pinned.then_some(true);
            if let Some(Some(label)) = seed.place {
                entry.name.clone_from(label);
            }
            ranked.push((seed.key, entry));
        }
    }
    (ranked, seen)
}

struct TopN {
    ranked: Vec<(Key, Entry)>,
    dirty: bool,
    done: bool,
}

impl TopN {
    fn entries(&self) -> Vec<Entry> {
        self.ranked.iter().map(|(_, entry)| entry.clone()).collect()
    }

    fn insert(&mut self, key: Key, entry: Entry, limit: usize) {
        let at = self
            .ranked
            .partition_point(|(other, _)| other.compare(&key).is_lt());
        if at < limit {
            if self.ranked.len() == limit {
                self.ranked.pop();
            }
            self.ranked.insert(at, (key, entry));
            self.dirty = true;
        }
    }

    fn floor(&self, limit: usize) -> f64 {
        if self.ranked.len() == limit {
            self.ranked[limit - 1].0.score
        } else {
            0.0
        }
    }
}

struct WalkResults {
    top: Mutex<TopN>,
    finished: Condvar,
    floor: AtomicU64,
    visited: AtomicUsize,
    matched: AtomicUsize,
}

fn walk(
    scan: &Scan<'_>,
    roots: &[PathBuf],
    ranking: &Ranking<'_>,
    seeded: &HashSet<PathBuf>,
    results: &WalkResults,
) {
    let mut walker = scan.walker(&roots[0]);
    for root in &roots[1..] {
        walker.add(root);
    }
    let threads = thread::available_parallelism()
        .map_or(1, usize::from)
        .min(8);
    let root_set: HashSet<_> = roots.iter().map(PathBuf::as_path).collect();
    walker.threads(threads).build_parallel().run(|| {
        Box::new(|item| {
            if scan.budget.stopped() || results.visited.load(Relaxed) >= VISIT_LIMIT {
                return WalkState::Quit;
            }
            let Ok(item) = item else {
                return WalkState::Continue;
            };
            let depth = item.depth();
            if depth == 0 {
                return WalkState::Continue;
            }
            if results.visited.fetch_add(1, Relaxed) >= VISIT_LIMIT {
                return WalkState::Quit;
            }
            let path = item.path();
            // The nested root gets its own visit, so its children only need one traversal.
            let state = if root_set.contains(path) {
                WalkState::Skip
            } else {
                WalkState::Continue
            };
            if !scan.allows(path) || seeded.contains(path) {
                return state;
            }
            let name = item.file_name().to_string_lossy();
            let root = path.ancestors().nth(depth).unwrap();
            let parent = path
                .parent()
                .and_then(|p| p.strip_prefix(root).ok())
                .unwrap_or(Path::new(""))
                .to_string_lossy();
            let quality = scan.query.quality(&name, &parent);
            if quality == 0.0 {
                return state;
            }
            let Some(kind) = item.file_type() else {
                return state;
            };
            if kind.is_symlink() {
                if !path
                    .canonicalize()
                    .is_ok_and(|p| !seeded.contains(&p) && scan.policy.visible_path(&p))
                {
                    return state;
                }
            } else if !kind.is_file() && !kind.is_dir() {
                return state;
            }

            let score = ranking.score(path, quality, ranking.frecency(path));
            let passes_floor = || score >= f64::from_bits(results.floor.load(Relaxed));
            if !scan.query.filtered && !passes_floor() {
                results.matched.fetch_add(1, Relaxed);
                return state;
            }
            if let Some(mut entry) = Entry::new(path, &scan.policy, "results")
                && scan.query.accepts(&entry)
            {
                results.matched.fetch_add(1, Relaxed);
                if passes_floor() {
                    entry.score = score;
                    entry.pinned = ranking.pinned.contains(path).then_some(true);
                    let key = Key {
                        score,
                        depth,
                        name_len: name.len(),
                        path: item.into_path(),
                    };
                    let mut top = results.top.lock().unwrap();
                    top.insert(key, entry, scan.limit);
                    results
                        .floor
                        .store(top.floor(scan.limit).to_bits(), Relaxed);
                }
            }
            state
        })
    });
}

pub(super) fn search(
    scan: &Scan<'_>,
    roots: &[PathBuf],
    scope: Option<&Path>,
    history: &Snapshot,
    result: &mut Results,
    started: Instant,
    on_batch: impl Fn(Value),
) {
    let ranking = Ranking::new(history, &scan.query.text);
    let (ranked, seeded) = seeds(scan, roots, scope, &ranking, result);
    let top = TopN {
        ranked,
        dirty: false,
        done: false,
    };
    let emit = |entries: Vec<Entry>, matched| {
        on_batch(json!({
            "done": false,
            "mode": "names",
            "entries": entries,
            "matchedCount": matched,
            "elapsedMs": started.elapsed().as_millis(),
            "partial": false,
        }));
    };
    if !top.ranked.is_empty() && !scan.budget.cancelled.load(Relaxed) {
        emit(top.entries(), result.matched);
    }
    if roots.is_empty() || (scan.compact && scan.query.text.trim().chars().count() == 1) {
        result.entries = top.ranked.into_iter().map(|(_, entry)| entry).collect();
        result.partial |= result.matched > scan.limit;
        return;
    }
    let results = WalkResults {
        floor: AtomicU64::new(top.floor(scan.limit).to_bits()),
        top: Mutex::new(top),
        finished: Condvar::new(),
        visited: AtomicUsize::new(0),
        matched: AtomicUsize::new(result.matched),
    };
    thread::scope(|threads| {
        let walker = threads.spawn(|| {
            walk(scan, roots, &ranking, &seeded, &results);
            results.top.lock().unwrap().done = true;
            results.finished.notify_one();
        });
        let mut next = started + Duration::from_millis(75);
        loop {
            let top = results.top.lock().unwrap();
            let (mut top, _) = results
                .finished
                .wait_timeout_while(top, next.saturating_duration_since(Instant::now()), |top| {
                    !top.done
                })
                .unwrap();
            if top.done || walker.is_finished() {
                break;
            }
            let entries = std::mem::take(&mut top.dirty).then(|| top.entries());
            drop(top);
            if let Some(entries) = entries
                && !scan.budget.cancelled.load(Relaxed)
            {
                emit(entries, results.matched.load(Relaxed));
            }
            next = Instant::now() + Duration::from_millis(240);
        }
    });
    result.matched = results.matched.into_inner();
    result.partial |= scan.budget.stopped()
        || results.visited.into_inner() >= VISIT_LIMIT
        || result.matched > scan.limit;
    result.entries = results
        .top
        .into_inner()
        .unwrap()
        .ranked
        .into_iter()
        .map(|(_, entry)| entry)
        .collect();
}
