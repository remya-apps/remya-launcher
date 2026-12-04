/// A searchable field prepared once (lowercased text, word starts, acronym).
#[derive(Clone, Debug)]
pub struct Field {
    lower: String,
    words: Vec<usize>,
    acronym: String,
    chars: usize,
}

impl Field {
    pub fn new(text: &str) -> Self {
        let mut lower = String::with_capacity(text.len());
        let mut words = Vec::new();
        let mut acronym = String::new();
        let mut original = text.chars().peekable();
        let mut previous = '\0';
        while let Some(current) = original.next() {
            let lowercase = current.to_lowercase();
            if current.is_alphanumeric()
                && (!previous.is_alphanumeric()
                    || is_caseless_letter(current)
                    || (is_caseless_letter(previous)
                        && (current.is_ascii()
                            || current.is_lowercase()
                            || current.is_uppercase()))
                    || (current.is_uppercase()
                        && (previous.is_lowercase()
                            || (previous.is_uppercase()
                                && original.peek().is_some_and(|next| next.is_lowercase())))))
            {
                words.push(lower.len());
                acronym.push(lowercase.clone().next().unwrap());
            }
            lower.extend(lowercase);
            previous = current;
        }
        let chars = lower.chars().count();
        Self {
            lower,
            words,
            acronym,
            chars,
        }
    }

    pub fn is_empty(&self) -> bool {
        self.lower.is_empty()
    }

    pub fn as_str(&self) -> &str {
        &self.lower
    }
}

fn is_caseless_letter(c: char) -> bool {
    !c.is_ascii() && c.is_alphabetic() && !c.is_lowercase() && !c.is_uppercase()
}

/// A normalized query.
#[derive(Clone, Debug)]
pub struct Query {
    phrase: String,
    compact: String,
    tokens: Vec<String>,
    chars: usize,
}

impl Query {
    pub fn new(raw: &str) -> Self {
        let tokens: Vec<_> = raw
            .to_lowercase()
            .split_whitespace()
            .map(str::to_owned)
            .collect();
        let phrase = tokens.join(" ");
        let chars = phrase.chars().count();
        Self {
            phrase,
            compact: tokens.concat(),
            tokens,
            chars,
        }
    }

    pub fn is_empty(&self) -> bool {
        self.phrase.is_empty()
    }

    pub fn phrase(&self) -> &str {
        &self.phrase
    }

    pub fn tokens(&self) -> &[String] {
        &self.tokens
    }

    pub(crate) fn chars(&self) -> usize {
        self.chars
    }
}

/// Quality in 0..=1 of one lowercase needle against a field.
pub fn quality(field: &Field, needle: &str) -> f64 {
    if needle.is_empty() || field.is_empty() {
        return 0.0;
    }
    if field.lower == needle {
        return 1.0;
    }
    let needle_chars = needle.chars().count();
    if field.lower.starts_with(needle) {
        return 0.90 + 0.05 * needle_chars as f64 / field.chars as f64;
    }
    if field
        .words
        .iter()
        .any(|&start| field.lower[start..].starts_with(needle))
    {
        return 0.82;
    }
    if needle_chars < 2 {
        return 0.0;
    }
    let compact = !needle.chars().any(char::is_whitespace);
    if compact && field.acronym.starts_with(needle) {
        return 0.80;
    }
    if compact && field.acronym.contains(needle) {
        return 0.55;
    }
    if field.lower.contains(needle) {
        return 0.50;
    }
    if compact
        && needle_chars >= 3
        && shortest_span(&field.lower, needle, 2 * needle_chars).is_some()
    {
        return 0.30;
    }
    0.0
}

fn is_subsequence<T: PartialEq>(
    mut text: impl Iterator<Item = T>,
    mut needle: impl Iterator<Item = T>,
) -> bool {
    needle.all(|expected| text.any(|c| c == expected))
}

fn shortest_span(text: &str, needle: &str, limit: usize) -> Option<usize> {
    if !is_subsequence(text.chars(), needle.chars()) {
        return None;
    }
    let mut needle = needle.chars();
    let first = needle.next()?;
    text.match_indices(first)
        .filter_map(|(start, _)| {
            let mut tail = text[start + first.len_utf8()..].chars().take(limit - 1);
            let mut span = 1;
            for expected in needle.clone() {
                span += tail.position(|c| c == expected)? + 1;
            }
            Some(span)
        })
        .min()
}

/// Best weighted quality over several fields.
pub fn best(fields: &[(&Field, f64)], query: &Query) -> f64 {
    if query.is_empty() {
        return 0.0;
    }
    let weighted_quality = |needle| {
        fields
            .iter()
            .map(|&(field, weight)| weight * quality(field, needle))
            .reduce(f64::max)
            .unwrap_or(0.0)
    };
    let phrase = weighted_quality(query.phrase());
    let tokens = query.tokens();
    if tokens.len() < 2 {
        return phrase;
    }
    let compact = 0.95 * weighted_quality(&query.compact);
    let mut total = 0.0;
    for token in tokens {
        let value = weighted_quality(token);
        if value == 0.0 {
            return phrase.max(compact).max(0.0);
        }
        total += value;
    }
    phrase
        .max(compact)
        .max(0.95 * (total / tokens.len() as f64))
}

fn can_match(text: &str, needle: &str) -> bool {
    if text.is_ascii() {
        return is_subsequence(text.bytes().map(|c| c.to_ascii_lowercase()), needle.bytes());
    }
    is_subsequence(text.chars().flat_map(char::to_lowercase), needle.chars())
}

/// Score one needle, preparing the field only if it could match.
pub fn quality_str(text: &str, needle: &str) -> f64 {
    if needle.is_empty() || !can_match(text, needle) {
        return 0.0;
    }
    quality(&Field::new(text), needle)
}

/// Score one query against a single field of weight 1.
pub fn best_str(text: &str, query: &Query) -> f64 {
    // A phrase or compact match must also contain every token as a subsequence.
    if query.is_empty() || !query.tokens().iter().all(|token| can_match(text, token)) {
        return 0.0;
    }
    best(&[(&Field::new(text), 1.0)], query)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn quality_uses_the_first_matching_rule() {
        let cases = [
            ("ALPHA", "alpha", 1.0),
            ("Alpha Beta", "alpha", 0.925),
            ("Alpha Beta", "beta", 0.82),
            ("Alpha Beta Gamma", "ab", 0.80),
            ("Alpha Beta Gamma", "bg", 0.55),
            ("Alpha Beta", "ha be", 0.50),
            ("axxxxxcxxaxbxc", "abc", 0.30),
            ("axxbxc", "abc", 0.30),
            ("axxxbxc", "abc", 0.0),
            ("αxβxγ", "αβγ", 0.30),
            ("a--c---b", "abc", 0.0),
            ("alpha", "", 0.0),
            ("", "alpha", 0.0),
        ];
        for (text, needle, expected) in cases {
            let actual = quality(&Field::new(text), needle);
            assert_eq!(actual, expected, "{text:?} / {needle:?}");
        }
    }

    #[test]
    fn matches_camel_case_initialisms_and_caseless_words() {
        let field = Field::new("HTTPServer nextItem2fast");
        assert_eq!(quality(&field, "server"), 0.82);
        assert_eq!(quality(&field, "item"), 0.82);
        assert_eq!(quality(&field, "hsni"), 0.80);
        assert_eq!(quality(&field, "2f"), 0.50);

        let field = Field::new("İ東京Server");
        assert_eq!(field.as_str(), "i\u{307}東京server");
        assert_eq!(quality(&field, "東"), 0.82);
        assert_eq!(quality(&field, "京"), 0.82);
        assert_eq!(quality(&field, "server"), 0.82);
        assert_eq!(quality(&field, "i東京s"), 0.80);
        assert_eq!(quality(&Field::new("東京2fast"), "2"), 0.82);
    }

    #[test]
    fn single_character_matches_stop_at_word_starts() {
        assert_eq!(quality(&Field::new("A"), "a"), 1.0);
        assert_eq!(quality(&Field::new("東京"), "東"), 0.925);
        assert_eq!(quality(&Field::new("Alpha Beta"), "b"), 0.82);
        assert_eq!(quality(&Field::new("Alpha Beta"), "p"), 0.0);
    }

    #[test]
    fn best_uses_weighted_phrase_token_and_compact_matches() {
        let query = Query::new(" \t ALPHA\u{2003}\n BeTa  ");
        assert_eq!(query.phrase(), "alpha beta");
        assert_eq!(query.tokens(), ["alpha", "beta"]);
        assert!(Query::new(" \t").is_empty());

        let alpha = Field::new("alpha");
        let beta = Field::new("beta");
        let phrase = Field::new("alpha beta");
        assert_eq!(best(&[(&alpha, 0.5)], &query), 0.0);
        assert_eq!(
            best(&[(&alpha, 0.5), (&beta, 0.8), (&beta, 0.3)], &query),
            0.95 * ((0.5 + 0.8) / 2.0)
        );
        assert_eq!(best(&[(&phrase, 0.9), (&alpha, 1.0)], &query), 0.9);
        assert_eq!(
            best(&[(&Field::new("ab"), 0.8)], &Query::new("a b")),
            0.95 * 0.8
        );
    }

    #[test]
    fn string_helpers_agree_with_prepared_fields() {
        let texts = [
            "",
            "ALPHA Beta!",
            "VisualStudioCode",
            "aXbXc",
            "İ東京Server",
        ];
        let needles = [
            "",
            "alpha",
            "alpha beta",
            "beta alpha",
            "beta absent",
            " v s c ",
            "vsc",
            "abc",
            "i\u{307}",
            "i東京s",
            "東 京",
            "京s",
            "τό",
        ];
        for text in texts {
            let field = Field::new(text);
            for needle in needles {
                let query = Query::new(needle);
                assert_eq!(quality_str(text, needle), quality(&field, needle));
                assert_eq!(best_str(text, &query), best(&[(&field, 1.0)], &query));
            }
        }
    }
}
