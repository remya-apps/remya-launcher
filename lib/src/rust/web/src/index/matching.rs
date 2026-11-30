use std::borrow::Cow;

use remya_launcher_core::text::{Field, Query, quality};
use url::Url;

use super::dto::IndexedRow;

pub(super) fn match_quality(row: &IndexedRow, url: &Url, query: &Query, full_url: bool) -> f64 {
    if query.is_empty() {
        return 1.0;
    }

    let phrase = query.phrase();
    let url_quality: f64 = if full_url {
        let full = row.normalized_url.to_lowercase();
        let scheme_end = url.scheme().len() + 3;
        let schemeless = &full[scheme_end..];
        let phrase = phrase.trim_end_matches('/');
        if full.trim_end_matches('/') == phrase || schemeless.trim_end_matches('/') == phrase {
            1.0
        } else if schemeless.starts_with(phrase) || full.starts_with(phrase) {
            0.95
        } else {
            0.0
        }
    } else {
        0.0
    };

    let host = row.host.strip_prefix("www.").unwrap_or(&row.host);
    let first_label = host.split('.').next().unwrap_or_default();
    let host = Field::new(host);
    let mut segments = url
        .path()
        .rsplit('/')
        .filter(|segment| !segment.is_empty())
        .map(|segment| Field::new(&decode_segment(segment)));
    let last_segment = segments.next();
    let other_segments: Vec<_> = segments.collect();
    let title = Field::new(&row.title);
    let folder = Field::new(&row.folder_path.join(" "));
    let query_string = url.query().map(Field::new);
    let fragment = url.fragment().map(Field::new);

    let mut overlap = false;
    let mut weighted = |needle: &str| {
        let label: f64 = if first_label == needle { 0.97 } else { 0.0 };
        let mut host_path = label.max(literal_quality(&host, needle));
        if let Some(segment) = &last_segment {
            host_path = host_path.max(0.90 * literal_quality(segment, needle));
        }
        for segment in &other_segments {
            host_path = host_path.max(0.82 * literal_quality(segment, needle));
        }
        let title_quality = match quality(&title, needle) {
            0.30 => 0.0,
            value => value,
        };
        overlap |= host_path > 0.0 && title_quality > 0.0;
        let low_weight = query_string
            .iter()
            .chain(&fragment)
            .map(|field| literal_quality(field, needle))
            .fold(0.0, f64::max);
        host_path
            .max(0.88 * title_quality)
            .max(0.60 * literal_quality(&folder, needle))
            .max(0.20 * low_weight)
    };

    let mut best = url_quality.max(weighted(phrase));
    if query.tokens().len() > 1 {
        let mut total = 0.0;
        let mut all_match = true;
        for token in query.tokens() {
            let value = weighted(token);
            all_match &= value > 0.0;
            total += value;
        }
        if all_match {
            best = best.max(0.95 * total / query.tokens().len() as f64);
        }
    }
    if overlap {
        (best + 0.04).min(1.0)
    } else {
        best
    }
}

fn literal_quality(field: &Field, needle: &str) -> f64 {
    if !field.as_str().contains(needle) {
        return 0.0;
    }
    match quality(field, needle) {
        0.55 | 0.80 => 0.50,
        value => value,
    }
}

fn decode_segment(segment: &str) -> Cow<'_, str> {
    if !segment.contains('%') {
        return Cow::Borrowed(segment);
    }
    let mut decoded = Vec::with_capacity(segment.len());
    let mut bytes = segment.as_bytes();
    while let Some((&byte, rest)) = bytes.split_first() {
        if let [b'%', high, low, tail @ ..] = bytes
            && let (Some(high), Some(low)) =
                ((*high as char).to_digit(16), (*low as char).to_digit(16))
        {
            decoded.push((high * 16 + low) as u8);
            bytes = tail;
        } else {
            decoded.push(byte);
            bytes = rest;
        }
    }
    Cow::Owned(
        String::from_utf8(decoded)
            .unwrap_or_else(|err| String::from_utf8_lossy(err.as_bytes()).into_owned()),
    )
}
