use super::*;

fn fixed_now() -> Zoned {
    "2026-12-14T10:00-05:00[America/New_York]".parse().unwrap()
}

fn candidate(query: &str) -> Candidate {
    preview(query, &fixed_now(), true).unwrap().result.unwrap()
}

fn error(query: &str, pinned: bool) -> Diagnostic {
    preview(query, &fixed_now(), pinned)
        .unwrap()
        .result
        .unwrap_err()
}

#[test]
fn certainty_and_full_consumption() {
    let now = fixed_now();
    for (query, certainty) in [
        ("2025-01-01", Certainty::Likely),
        ("2025-01-01+5", Certainty::Likely),
        ("2025-1-1+5day", Certainty::Certain),
        ("today+5", Certainty::Certain),
        ("2025-12-25 - 2025-11-24", Certainty::Certain),
        ("2025-11-24 to 2025-12-25", Certainty::Certain),
        ("2025-1-1+5", Certainty::Possible),
        ("2025/1/1", Certainty::Possible),
        ("2025-1-1 - 2025-11-24", Certainty::Possible),
    ] {
        let reading = preview(query, &now, false).unwrap();
        assert_eq!(reading.certainty, certainty, "{query}");
        assert!(reading.result.is_ok(), "{query}");
    }
    for query in [
        "1024-1-1",
        "2025-1-1*2",
        "2025-02-30",
        "2025/01-01",
        "2025-01-01 + 1.5d",
        "today + - 5d",
        "today + 2 days 3",
        "today + 2 3 hours",
        "2025-01-01 +",
        "today to ",
        "1+1",
        "3pm PST in beijing",
    ] {
        assert!(preview(query, &now, false).is_none(), "{query}");
    }
    assert_eq!(error("2025-02-30 + 1d", false).code, "invalid_date");
    assert!(starts_with_iso_date(" 2025-02-30 + 5"));
    assert!(!starts_with_iso_date("2025-2-30"));
    assert!(!starts_with_iso_date("2025/02/30"));
}

#[test]
fn offsets_and_formats() {
    let result = candidate("ToDaY+2wk3D");
    assert_eq!(result.normalized, "2026-12-14 + 2 weeks 3 days");
    assert_eq!(
        result.value,
        json!({
            "tag": "date", "date": "2026-12-31", "weekday": "Thu", "display": "2026-12-31"
        })
    );
    assert_eq!(
        result
            .formats
            .iter()
            .map(|f| f.label.as_str())
            .collect::<Vec<_>>(),
        ["2026-12-31", "Thu, Dec 31, 2026", "2026-W53-4"]
    );
    assert_eq!(result.provenance, Some(json!({"kind":"jiff_civil"})));

    let result = candidate("2025-01-01T14:30 - 1 hr + 90 s");
    assert_eq!(result.normalized, "2025-01-01 14:30 - 1 hour + 90 seconds");
    assert_eq!(result.value["display"], "2025-01-01 13:31:30");
    assert_eq!(result.formats[1].label, "Wed, Jan 1, 2025, 13:31:30");
    assert_eq!(result.formats[3].label, "Unix 1735756290");
    assert_eq!(result.formats[3].copy_text, "1735756290");

    let result = candidate("today + 5 - 3 d + 1wk");
    assert_eq!(result.value["date"], "2026-12-23");
    assert_eq!(result.assumptions, ["5 read as days"]);
    assert_eq!(
        candidate("2025-01-01 + 10d 11d").value["date"],
        "2025-01-22"
    );
    assert_eq!(
        candidate(" 2025-01-01  t  14:30  -  1 h  5 min ").normalized,
        "2025-01-01 14:30 - 1 hour 5 minutes"
    );
}

#[test]
fn calendar_clamping_and_daylight_saving() {
    let result = candidate("2024-02-29 + 1y");
    assert_eq!(result.value["date"], "2025-02-28");
    assert_eq!(
        result.assumptions,
        ["Feb 29 + 1 year → Feb 28 (end of month)"]
    );

    let result = candidate("2025-01-31 + 1mo + 1d");
    assert_eq!(result.value["date"], "2025-03-01");
    assert_eq!(
        result.assumptions,
        ["Jan 31 + 1 month → Feb 28 (end of month)"]
    );

    let result = candidate("2025-03-09 02:30");
    assert_eq!(result.value["time"], "03:30");
    assert_eq!(
        result.assumptions,
        ["02:30 does not exist on 2025-03-09, read as 03:30"]
    );

    let result = candidate("2025-03-08 02:30 + 1d 2h");
    assert_eq!(result.value["time"], "05:30");
    assert_eq!(
        result.assumptions,
        ["02:30 does not exist on 2025-03-09, read as 03:30"]
    );

    assert_eq!(candidate("2025-03-08 12:00 + 1d").value["time"], "12:00");
    assert_eq!(candidate("2025-03-08 12:00 + 24h").value["time"], "13:00");
    assert_eq!(candidate("2025-03-09 + 4h").value["time"], "05:00");
}

#[test]
fn date_and_elapsed_differences() {
    let positive = candidate("2025-11-24 TO 2025-12-25");
    assert_eq!(positive.normalized, "2025-12-25 - 2025-11-24");
    assert_eq!(positive.interpretation, "2025-11-24 → 2025-12-25");
    assert_eq!(
        positive.value,
        json!({"tag":"date_difference", "days":31, "display":"31 days"})
    );
    assert_eq!(positive.formats[1].label, "4 weeks 3 days");
    assert_eq!(positive.formats[2].label, "1 month 1 day");

    let negative = candidate("2025-11-24 - 2025-12-25");
    assert_eq!(negative.value["days"], -31);
    assert_eq!(negative.formats[1].label, "-4 weeks 3 days");
    assert_eq!(negative.formats[2].label, "-1 month 1 day");

    assert_eq!(
        candidate("2025-11-24 - 2025-11-24").value["display"],
        "0 days"
    );
    assert_eq!(
        candidate("2025-11-24 10:00 - 2025-11-24 10:00").value["display"],
        "0 days"
    );
    let elapsed = candidate("2025-11-25 12:30 - 2025-11-24 10:00");
    assert_eq!(elapsed.value["display"], "1 day 2 hours 30 minutes");
    assert_eq!(elapsed.formats[1].label, "26 hours 30 minutes");

    let dst = candidate("2025-03-10 00:00 - 2025-03-09");
    assert_eq!(dst.value["days"], 0);
    assert_eq!(dst.value["display"], "23 hours");

    let short = candidate("2025-03-09 - 2025-03-10 00:00");
    assert_eq!(short.value["days"], 0);
    assert_eq!(short.value["display"], "-23 hours");
}

#[test]
fn diagnostics_include_date_type_and_replacement_span() {
    let invalid = error("2025-02-30", true);
    assert_eq!(invalid.code, "invalid_date");
    assert_eq!(
        invalid.parameters,
        json!({"type": "date", "year": 2025, "month": 2, "days": 28})
    );
    let invalid = error("2024-02-30 + 3h", false);
    assert_eq!(invalid.parameters["days"], 29);
    let invalid = error("2024-13-30", true);
    assert_eq!(
        invalid.parameters,
        json!({"type":"date","year":2024,"month":13})
    );

    let incomplete = error("today + 2d - ", true);
    assert_eq!(incomplete.code, "incomplete_input");
    assert_eq!(incomplete.severity, "warning");
    assert_eq!(incomplete.parameters["type"], "date");
    assert_eq!(error("today to", true).code, "incomplete_input");

    let ambiguous = error("\u{2003} 2025-01-01 + 3M + 2 d  ", false);
    assert_eq!(ambiguous.code, "ambiguous_time_unit");
    assert_eq!(ambiguous.parameters, json!({"type":"date","unit":"m"}));
    assert_eq!(ambiguous.span, Some(json!({"startUtf16":16,"endUtf16":17})));
    assert_eq!(
        ambiguous.suggestions[0],
        json!({
            "id":"months","label":"2025-01-01 + 3mo + 2 d","detail":"3 months",
            "replacement":{"startUtf16":16,"endUtf16":17,"text":"mo"}
        })
    );
    assert_eq!(ambiguous.suggestions[1]["label"], "2025-01-01 + 3min + 2 d");
    assert_eq!(ambiguous.suggestions[1]["detail"], "3 minutes");

    for query in [
        "2025-01-01 + 99999999999y",
        "2025-01-01 + 9223372036854775808s",
        "2025-01-01 + 1s 9223372036854775807s",
        "9999-12-31 + 1d",
    ] {
        let diagnostic = error(query, true);
        assert_eq!(diagnostic.code, "numeric_overflow", "{query}");
        assert_eq!(diagnostic.parameters["type"], "date");
    }
}

#[test]
fn normalized_result_round_trips() {
    for query in [
        "today+5",
        "2025-1-1+5day",
        "tomorrow+2wk3d",
        "2025-1-1T14:30-1h",
        "yesterday + 1 min + 2 sec",
        "now - 60s",
        "2025-03-09 02:30",
        "2025-11-24 to 2025-12-25",
        "today to now",
    ] {
        let initial = candidate(query);
        let normalized = candidate(&initial.normalized);
        assert_eq!(initial.value, normalized.value, "{query}");
        assert_eq!(initial.normalized, normalized.normalized, "{query}");
    }

    for clock in [
        "2026-12-14T10:00:21.420-05:00[America/New_York]",
        "2025-11-02T01:30:21-05:00[America/New_York]",
    ] {
        let now: Zoned = clock.parse().unwrap();
        let minute_display = preview("now", &now, true).unwrap().result.unwrap();
        assert_eq!(
            minute_display.value["time"],
            display_clock(now.time(), false)
        );
        let initial = preview("now - 1s", &now, true).unwrap().result.unwrap();
        let normalized = preview(&initial.normalized, &now, true)
            .unwrap()
            .result
            .unwrap();
        assert_eq!(initial.value, normalized.value, "{clock}");
        assert_eq!(
            initial.formats[3].copy_text, normalized.formats[3].copy_text,
            "{clock}"
        );
    }
}
