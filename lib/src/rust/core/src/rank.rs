use crate::text::Query;

#[derive(Clone, Copy, Debug)]
pub enum Kind {
    App,
    Page,
    File,
}

impl Kind {
    const fn prior(self) -> f64 {
        match self {
            Self::App => 1.0,
            Self::Page | Self::File => 0.9,
        }
    }

    pub const fn saturation(self) -> f64 {
        match self {
            Self::App => 5.0,
            Self::Page | Self::File => 8.0,
        }
    }
}

pub const HABIT_HALF_LIFE_DAYS: f64 = 14.0;
pub const AFFINITY_HALF_LIFE_DAYS: f64 = 30.0;
const SECONDS_PER_DAY: f64 = 86_400.0;

/// Exponential decay with negative ages treated as zero.
pub fn decay(age_secs: f64, half_life_days: f64) -> f64 {
    2.0_f64.powf(-age_secs.max(0.0) / (half_life_days * SECONDS_PER_DAY))
}

/// Sum the decayed weights of all use events.
pub fn frecency(ages_secs: impl IntoIterator<Item = f64>) -> f64 {
    ages_secs
        .into_iter()
        .map(|age| decay(age, HABIT_HALF_LIFE_DAYS))
        .sum()
}

pub fn habit(kind: Kind, frecency: f64, pinned: bool) -> f64 {
    let value = if frecency > 0.0 {
        frecency / (frecency + kind.saturation())
    } else {
        0.0
    };
    if pinned { value.max(0.5) } else { value }
}

/// Query affinity from picks given as normalized stored queries and ages in seconds.
pub fn affinity<'a>(picks: impl IntoIterator<Item = (&'a str, f64)>, query: &Query) -> f64 {
    if query.is_empty() {
        return 0.0;
    }
    let mut total = 0.0;
    for (stored, age) in picks {
        let weight = if stored == query.phrase() {
            1.0
        } else if stored.starts_with(query.phrase()) {
            query.chars() as f64 / stored.chars().count() as f64
        } else {
            continue;
        };
        total += decay(age, AFFINITY_HALF_LIFE_DAYS) * weight;
    }
    // Convex, so a single stray pick stays weak while repeated picks dominate.
    let squared = total * total;
    squared / (squared + 4.0)
}

#[derive(Clone, Copy, Debug)]
pub struct Signals {
    pub quality: f64,
    pub habit: f64,
    pub affinity: f64,
}

pub fn score(kind: Kind, s: Signals) -> f64 {
    if s.quality <= 0.0 {
        return 0.0;
    }
    let base = kind.prior() * s.quality * (1.0 + 0.6 * s.habit + 1.5 * s.affinity);
    if matches!(kind, Kind::File) && s.habit == 0.0 && s.affinity == 0.0 {
        base * 0.8
    } else {
        base
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::text::{Field, quality};

    #[test]
    fn habit_uses_decay_saturation_and_pin_floor() {
        let uses = frecency([-1.0, 14.0 * SECONDS_PER_DAY]);
        assert_eq!(uses, 1.5);
        assert_eq!(habit(Kind::App, 5.0, false), 0.5);
        assert_eq!(habit(Kind::Page, 8.0, false), 0.5);
        assert_eq!(habit(Kind::File, 8.0, false), 0.5);
        assert_eq!(habit(Kind::App, -1.0, false), 0.0);
        assert_eq!(habit(Kind::App, f64::NAN, false), 0.0);
        assert_eq!(habit(Kind::App, uses, true), 0.5);
        assert_eq!(habit(Kind::App, 10.0, true), 2.0 / 3.0);
    }

    #[test]
    fn affinity_weights_prefixes_by_character_count_and_decays_picks() {
        let query = Query::new(" 東 ");
        assert_eq!(affinity([("東", 0.0)], &query), 0.2);
        assert_eq!(affinity([("東", 0.0); 2], &query), 0.5);
        assert_eq!(affinity([("西東", 0.0)], &query), 0.0);
        assert_eq!(
            affinity([("東", 30.0 * SECONDS_PER_DAY)], &query),
            1.0 / 17.0
        );
        let longer = affinity([("東ab", 0.0); 3], &query);
        assert!((longer - 0.2).abs() < 1e-9);
        assert_eq!(affinity([("東", 0.0)], &Query::new(" ")), 0.0);
    }

    #[test]
    fn established_app_habit_can_outweigh_one_recent_pick() {
        let query = Query::new("term");
        let prefix = quality(&Field::new("terminal"), query.phrase());
        let habitual = Signals {
            quality: prefix,
            habit: habit(Kind::App, frecency([SECONDS_PER_DAY; 40]), false),
            affinity: 0.0,
        };
        let picked = Signals {
            quality: prefix,
            habit: habit(Kind::App, frecency([0.0]), false),
            affinity: affinity([("term", 0.0)], &query),
        };
        assert!(score(Kind::App, habitual) > score(Kind::App, picked));
    }

    #[test]
    fn six_recent_picks_can_lift_a_substring_above_a_prefix() {
        let query = Query::new("term");
        let habit = habit(Kind::App, frecency([0.0; 5]), false);
        let picked = Signals {
            quality: quality(&Field::new("intermingle"), query.phrase()),
            habit,
            affinity: affinity([("term", SECONDS_PER_DAY); 6], &query),
        };
        let prefix = Signals {
            quality: quality(&Field::new("terminal emulator"), query.phrase()),
            habit,
            affinity: 0.0,
        };
        assert!(score(Kind::App, picked) > score(Kind::App, prefix));
    }

    #[test]
    fn unused_exact_match_beats_an_unused_prefix() {
        let exact = Signals {
            quality: quality(&Field::new("term"), "term"),
            habit: 0.0,
            affinity: 0.0,
        };
        let prefix = Signals {
            quality: quality(&Field::new("terminal"), "term"),
            ..exact
        };
        assert!(score(Kind::Page, exact) > score(Kind::Page, prefix));
        assert_eq!(score(Kind::Page, exact), 0.9);
    }

    #[test]
    fn never_used_file_loses_to_an_equally_matching_visited_file() {
        let unused = Signals {
            quality: 1.0,
            habit: 0.0,
            affinity: 0.0,
        };
        let visited = Signals {
            habit: habit(Kind::File, frecency([0.0]), false),
            ..unused
        };
        assert!(score(Kind::File, visited) > score(Kind::File, unused));
        assert_eq!(score(Kind::File, unused), 0.9 * 0.8);
        assert_eq!(
            score(
                Kind::File,
                Signals {
                    quality: 0.0,
                    ..visited
                }
            ),
            0.0
        );
    }
}
