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

#[test]
fn extended_moments() {
    for (query, display, certainty) in [
        ("2024.03.20", "2024-03-20", Certainty::Possible),
        ("2024年3月20日", "2024-03-20", Certainty::Certain),
        ("2024 年 3 月 20 号", "2024-03-20", Certainty::Certain),
        ("2024年3月20號", "2024-03-20", Certainty::Certain),
        ("Mar 20 2024", "2024-03-20", Certainty::Certain),
        ("March 20, 2024", "2024-03-20", Certainty::Certain),
        ("20 Mar 2024", "2024-03-20", Certainty::Certain),
        ("Mar 20", "2026-03-20", Certainty::Certain),
        ("20 March", "2026-03-20", Certainty::Certain),
        ("sEpT. 21st 2024", "2024-09-21", Certainty::Certain),
        ("2nd Feb.", "2026-02-02", Certainty::Certain),
        ("3rd December", "2026-12-03", Certainty::Certain),
        ("20th Mar 14:30", "2026-03-20 14:30", Certainty::Certain),
        ("Mar 20 2024 + 3d", "2024-03-23", Certainty::Certain),
        ("Mar 20 + 3d", "2026-03-23", Certainty::Certain),
        ("NEXT Monday", "2026-12-21", Certainty::Certain),
        ("last Mon", "2026-12-07", Certainty::Certain),
        ("next tues", "2026-12-15", Certainty::Certain),
        ("last Tuesday", "2026-12-08", Certainty::Certain),
        ("next Wed", "2026-12-16", Certainty::Certain),
        ("last wednesday", "2026-12-09", Certainty::Certain),
        ("next thur", "2026-12-17", Certainty::Certain),
        ("last thurs", "2026-12-10", Certainty::Certain),
        ("next Thursday", "2026-12-17", Certainty::Certain),
        ("last Fri", "2026-12-11", Certainty::Certain),
        ("next Saturday", "2026-12-19", Certainty::Certain),
        ("last Sun", "2026-12-13", Certainty::Certain),
        ("next week", "2026-12-21", Certainty::Certain),
        ("last week", "2026-12-07", Certainty::Certain),
        ("next month", "2027-01-14", Certainty::Certain),
        ("last month", "2026-11-14", Certainty::Certain),
        ("next year", "2027-12-14", Certainty::Certain),
        ("last year", "2025-12-14", Certainty::Certain),
        ("今天", "2026-12-14", Certainty::Certain),
        ("明天", "2026-12-15", Certainty::Certain),
        ("昨天", "2026-12-13", Certainty::Certain),
        ("后天", "2026-12-16", Certainty::Certain),
        ("後天", "2026-12-16", Certainty::Certain),
        ("前天", "2026-12-12", Certainty::Certain),
        ("现在", "2026-12-14 10:00", Certainty::Certain),
        ("現在", "2026-12-14 10:00", Certainty::Certain),
        ("today 9:30", "2026-12-14 09:30", Certainty::Certain),
        ("tomorrow 3pm", "2026-12-15 15:00", Certainty::Certain),
        ("2024-03-20 3 pm", "2024-03-20 15:00", Certainty::Certain),
        ("2024.03.20 9:30am", "2024-03-20 09:30", Certainty::Certain),
        ("today 12 AM", "2026-12-14 00:00", Certainty::Certain),
        ("today 12pm", "2026-12-14 12:00", Certainty::Certain),
        ("今天9:30", "2026-12-14 09:30", Certainty::Certain),
        ("2024年3月20日3pm", "2024-03-20 15:00", Certainty::Certain),
        ("20240320 + 2 weeks", "2024-04-03", Certainty::Certain),
    ] {
        let reading = preview(query, &fixed_now(), false).unwrap();
        assert_eq!(reading.certainty, certainty, "{query}");
        let result = reading.result.unwrap();
        assert_eq!(result.value["display"], display, "{query}");
        let reparsed = candidate(&result.normalized);
        assert_eq!(result.value, reparsed.value, "{query}");
        assert_eq!(result.normalized, reparsed.normalized, "{query}");
    }
    assert_eq!(candidate("20240320").normalized, "2024-03-20");
    assert_eq!(candidate("20240320+5").value["date"], "2024-03-25");
    assert_eq!(candidate("20240320-20240321").value["days"], -1);
    assert_eq!(error("Feb 30", false).code, "invalid_date");
}

#[test]
fn arithmetic_groups_and_natural_offsets() {
    for (query, normalized, display) in [
        (
            "today - (2 weeks + 3 days)",
            "2026-12-14 - 2 weeks - 3 days",
            "2026-11-27",
        ),
        (
            "today - (2 weeks - 3 days)",
            "2026-12-14 - 2 weeks + 3 days",
            "2026-12-03",
        ),
        (
            "today - (2 weeks - (3 days + 1 week))",
            "2026-12-14 - 2 weeks + 3 days + 1 week",
            "2026-12-10",
        ),
        (
            "today - (2 weeks - (3 days + 1 week",
            "2026-12-14 - 2 weeks + 3 days + 1 week",
            "2026-12-10",
        ),
        ("2 weeks PLUS today", "2026-12-14 + 2 weeks", "2026-12-28"),
        (
            "(2 weeks minus 3 days) + today",
            "2026-12-14 + 2 weeks - 3 days",
            "2026-12-25",
        ),
        (
            "(today + 1 week) - 2d",
            "2026-12-14 + 1 week - 2 days",
            "2026-12-19",
        ),
        (
            "2024-01-31 + (1 month + 1 month)",
            "2024-01-31 + 1 month + 1 month",
            "2024-03-29",
        ),
        ("3 days ago", "2026-12-14 - 3 days", "2026-12-11"),
        ("a week AGO", "2026-12-14 - 1 week", "2026-12-07"),
        (
            "an hour ago",
            "2026-12-14 10:00 - 1 hour",
            "2026-12-14 09:00",
        ),
        (
            "2 days 3 hours ago",
            "2026-12-14 10:00 - 2 days 3 hours",
            "2026-12-12 07:00",
        ),
        ("2 weeks from today", "2026-12-14 + 2 weeks", "2026-12-28"),
        (
            "3 hours from now",
            "2026-12-14 10:00 + 3 hours",
            "2026-12-14 13:00",
        ),
        ("a day from 2024-03-20", "2024-03-20 + 1 day", "2024-03-21"),
        ("in 2 months", "2026-12-14 + 2 months", "2027-02-14"),
        (
            "IN AN hour",
            "2026-12-14 10:00 + 1 hour",
            "2026-12-14 11:00",
        ),
        ("2 days after tomorrow", "2026-12-15 + 2 days", "2026-12-17"),
        (
            "a month before Mar 20 2024",
            "2024-03-20 - 1 month",
            "2024-02-20",
        ),
        ("3天后", "2026-12-14 + 3 days", "2026-12-17"),
        ("2周前", "2026-12-14 - 2 weeks", "2026-11-30"),
        ("3个月后", "2026-12-14 + 3 months", "2027-03-14"),
        ("今天 + 2週3日", "2026-12-14 + 2 weeks 3 days", "2026-12-31"),
        (
            "today + (1年 + 1個月)",
            "2026-12-14 + 1 year + 1 month",
            "2028-01-14",
        ),
        (
            "today + 1个小时2分钟3秒钟",
            "2026-12-14 + 1 hour 2 minutes 3 seconds",
            "2026-12-14 01:02:03",
        ),
    ] {
        let reading = preview(query, &fixed_now(), false).unwrap();
        assert_eq!(reading.certainty, Certainty::Certain, "{query}");
        let result = reading.result.unwrap();
        assert_eq!(result.normalized, normalized, "{query}");
        assert_eq!(result.value["display"], display, "{query}");
        let reparsed = candidate(normalized);
        assert_eq!(result.value, reparsed.value, "{query}");
        assert_eq!(result.normalized, reparsed.normalized, "{query}");
    }

    for (aliases, unit) in [
        (&["天", "日"][..], "day"),
        (&["周", "週", "星期", "礼拜", "禮拜"][..], "week"),
        (&["个月", "個月", "月"][..], "month"),
        (&["年"][..], "year"),
        (&["小时", "小時", "个小时", "個小時"][..], "hour"),
        (&["分钟", "分鐘", "分"][..], "minute"),
        (&["秒", "秒钟", "秒鐘"][..], "second"),
    ] {
        for alias in aliases {
            let result = candidate(&format!("today + 1{alias}"));
            assert_eq!(result.normalized, format!("2026-12-14 + 1 {unit}"));
        }
    }
    for suffix in ["后", "後", "以后", "之后", "之後", "以後"] {
        assert_eq!(
            candidate(&format!("3天{suffix}")).value["date"],
            "2026-12-17"
        );
    }
    for suffix in ["前", "以前", "之前"] {
        assert_eq!(
            candidate(&format!("2天{suffix}")).value["date"],
            "2026-12-12"
        );
    }
}

#[test]
fn extended_differences() {
    for (query, normalized, display) in [
        ("today-(2024-03-20)", "2026-12-14 - 2024-03-20", "999 days"),
        (
            "today - (2024-03-20 + 1 week)",
            "2026-12-14 - (2024-03-20 + 1 week)",
            "992 days",
        ),
        ("today - 20240320", "2026-12-14 - 2024-03-20", "999 days"),
        ("today minus yesterday", "2026-12-14 - 2026-12-13", "1 day"),
        ("yesterday to today", "2026-12-14 - 2026-12-13", "1 day"),
        ("yesterday UNTIL today", "2026-12-14 - 2026-12-13", "1 day"),
        ("yesterday till today", "2026-12-14 - 2026-12-13", "1 day"),
        ("yesterday->today", "2026-12-14 - 2026-12-13", "1 day"),
        ("yesterday→today", "2026-12-14 - 2026-12-13", "1 day"),
        (
            "between yesterday and today",
            "2026-12-14 - 2026-12-13",
            "1 day",
        ),
        (
            "from yesterday to today",
            "2026-12-14 - 2026-12-13",
            "1 day",
        ),
        (
            "days since 2024-03-20",
            "2026-12-14 - 2024-03-20",
            "999 days",
        ),
        (
            "days until 2026-12-25",
            "2026-12-25 - 2026-12-14",
            "11 days",
        ),
        (
            "how long since yesterday",
            "2026-12-14 - 2026-12-13",
            "1 day",
        ),
        ("weeks since yesterday", "2026-12-14 - 2026-12-13", "1 day"),
        ("months until tomorrow", "2026-12-15 - 2026-12-14", "1 day"),
        ("years since yesterday", "2026-12-14 - 2026-12-13", "1 day"),
        (
            "hours since today 9:30am",
            "2026-12-14 10:00 - 2026-12-14 09:30",
            "30 minutes",
        ),
        (
            "until today 3pm",
            "2026-12-14 15:00 - 2026-12-14 10:00",
            "5 hours",
        ),
        ("since now", "2026-12-14 10:00 - 2026-12-14 10:00", "0 days"),
        (
            "(today + 2h) - (today + 1h)",
            "(2026-12-14 + 2 hours) - (2026-12-14 + 1 hour)",
            "1 hour",
        ),
        (
            "from (today - 1 week) to (today + 1 day)",
            "(2026-12-14 + 1 day) - (2026-12-14 - 1 week)",
            "8 days",
        ),
    ] {
        let reading = preview(query, &fixed_now(), false).unwrap();
        assert_eq!(reading.certainty, Certainty::Certain, "{query}");
        let result = reading.result.unwrap();
        assert_eq!(result.value["tag"], "date_difference", "{query}");
        assert_eq!(result.normalized, normalized, "{query}");
        assert_eq!(result.value["display"], display, "{query}");
        let reparsed = candidate(normalized);
        assert_eq!(result.value, reparsed.value, "{query}");
        assert_eq!(result.normalized, reparsed.normalized, "{query}");
    }
}

#[test]
fn extended_rejection_and_admission() {
    let now = fixed_now();
    for query in [
        "1+1",
        "20240320",
        "20240320+5",
        "20240320-20240321",
        "3 days to hours",
        "5 min to s",
        "3pm PST in beijing",
        "1.5d",
        "255 to dec",
        "may",
        "5 sec",
        "03/04/2024",
        "(1+2)*3",
        "2 weeks + 3 days",
        "in",
        "in 5 cm",
        "today + a day",
        "today + 1.5d",
        "today + 2 business days",
        "today + tomorrow",
        "2 weeks - today",
        "today - yesterday + 1d",
        "(today - yesterday) - today",
        "today - (2024-03-20))",
        "today - ()",
        "Monday",
        "today 0pm",
        "today 13pm",
        "today 9",
        "today 9:3",
        "today-2026.md",
        "now-playing",
        "today -",
        "today-(",
    ] {
        assert!(preview(query, &now, false).is_none(), "{query}");
        assert!(!admits_all(query), "{query}");
    }
    for query in [
        "today",
        "now",
        "Mar 20",
        "2024年3月20日",
        "next week",
        "2024.03.20 + 5",
    ] {
        assert!(!admits_all(query), "{query}");
    }
    for query in [
        "today - (2 days)",
        "today-(2024-03-20",
        "in 1 day",
        "3m ago",
        "2周前",
        "days until tomorrow",
        "20240320+2 weeks",
        "between today and tomorrow",
        "2024-03-20 - 2025-01-01",
    ] {
        assert!(admits_all(query), "{query}");
    }
    for query in ["today-(", "today - (2 weeks +", "today plus", "today to"] {
        assert_eq!(error(query, true).code, "incomplete_input", "{query}");
    }
    for query in ["", "1+", "2 weeks +", "(2 days +"] {
        assert!(preview(query, &now, true).is_none(), "{query}");
    }
    assert!(preview("today-(2024-03-20))", &now, true).is_none());
    let nested = |depth| format!("today + {}1d{}", "(".repeat(depth), ")".repeat(depth));
    assert!(preview(&nested(32), &now, false).is_some());
    assert!(preview(&nested(33), &now, true).is_none());
}

#[test]
fn extended_ambiguous_spans() {
    for (query, start, end, label) in [
        ("today - (3m)", 10, 11, "today - (3mo)"),
        ("3m ago", 1, 2, "3mo ago"),
        ("  今天＋（3m）", 7, 8, "今天+(3mo)"),
        ("today - (Mar 20 + 3m)", 19, 20, "today - (Mar 20 + 3mo)"),
    ] {
        let shadow = crate::math::normalize(query, 512).unwrap();
        let diagnostic = error(&shadow, false);
        assert_eq!(diagnostic.code, "ambiguous_time_unit", "{query}");
        assert_eq!(
            diagnostic.span,
            Some(json!({"startUtf16":start,"endUtf16":end})),
            "{query}"
        );
        assert_eq!(diagnostic.suggestions[0]["label"], label, "{query}");
        assert_eq!(
            diagnostic.suggestions[1]["replacement"],
            json!({"startUtf16":start,"endUtf16":end,"text":"min"})
        );
    }
    let query = crate::math::normalize("today－（２０２４-０３-２０）", 512).unwrap();
    assert_eq!(candidate(&query).value["tag"], "date_difference");
}
