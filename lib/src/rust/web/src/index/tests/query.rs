use serde_json::Value;
use url::Url;

use super::{make_entry, make_profile, open_test_index};
use crate::index::Search;

#[test]
fn broad_search_retains_bookmarks_and_supports_explicit_profile_scope() {
    let (_dir, mut idx) = open_test_index();
    let history = make_profile("history", "firefox", "Firefox", "History");
    let bookmarks = make_profile("bookmarks", "chromium", "Chromium", "Bookmarks");
    idx.set_enabled(&history.id, true).unwrap();
    idx.set_enabled(&bookmarks.id, true).unwrap();
    idx.replace(
        &history,
        (0..4100)
            .map(|i| {
                make_entry(
                    &i.to_string(),
                    false,
                    &format!("https://history.example.org/docs/{i}"),
                    "Reference for documentation",
                    1,
                    Some(1_700_000_000_000 + i),
                    &[],
                )
            })
            .collect(),
    )
    .unwrap();
    idx.replace(
        &bookmarks,
        vec![make_entry(
            "1",
            true,
            "https://saved.example.org/",
            "Saved documentation",
            0,
            None,
            &[],
        )],
    )
    .unwrap();

    let request = Search {
        query: "documentation",
        engine_id: None,
        profile_ids: None,
        limit: 10,
    };
    let all = idx.search(request, false).unwrap();
    assert_eq!(
        all["groups"][0]["items"][0]["url"],
        "https://saved.example.org/"
    );
    assert_eq!(all["groups"][0]["items"].as_array().unwrap().len(), 10);
    let selected_profiles = [bookmarks.id];
    let scoped = idx
        .search(
            Search {
                profile_ids: Some(&selected_profiles),
                ..request
            },
            false,
        )
        .unwrap();
    assert_eq!(scoped["matchedCount"], 1);
    assert_eq!(
        scoped["groups"][0]["items"][0]["url"],
        "https://saved.example.org/"
    );
}

#[test]
fn cross_profile_grouped_dedup_and_prelimit_counts() {
    let (_dir, mut idx) = open_test_index();
    let fx = make_profile("fx-work", "firefox", "Firefox", "Work");
    let cr = make_profile("cr-main", "chromium", "Chromium", "Main");
    idx.set_enabled(&fx.id, true).unwrap();
    idx.set_enabled(&cr.id, true).unwrap();

    idx.replace(
        &fx,
        vec![
            make_entry(
                "b1",
                true,
                "https://wiki.hypr.land:443/",
                "Hyprland Wiki",
                0,
                None,
                &["Linux", "WM"],
            ),
            make_entry(
                "h1",
                false,
                "https://wiki.hypr.land/?utm_source=fx",
                "Hyprland Query Variant",
                5,
                Some(1_700_000_000_000),
                &[],
            ),
        ],
    )
    .unwrap();

    idx.replace(
        &cr,
        vec![
            make_entry(
                "b9",
                true,
                "https://wiki.hypr.land",
                "Hyprland Wiki",
                0,
                None,
                &["Docs"],
            ),
            make_entry(
                "h9",
                false,
                "https://wiki.hypr.land/",
                "Hyprland Wiki",
                12,
                Some(1_700_000_010_000),
                &[],
            ),
            make_entry(
                "h10",
                false,
                "https://wiki.hypr.land/Configuring/",
                "Hyprland Configuring",
                3,
                Some(1_699_999_000_000),
                &[],
            ),
        ],
    )
    .unwrap();

    let res = idx
        .search_at(
            Search {
                query: "hypr",
                engine_id: None,
                profile_ids: None,
                limit: 2,
            },
            true,
            1_700_000_020_000,
        )
        .unwrap();

    assert_eq!(res["matchedCount"], 2);
    assert_eq!(res["sync"]["stale"], true);

    let groups = res["groups"].as_array().unwrap();
    assert_eq!(groups[0]["kind"], "pages");
    assert_eq!(groups[1]["kind"], "search");

    let pages = groups[0]["items"].as_array().unwrap();
    assert_eq!(pages.len(), 2);
    let page = &pages[0];
    assert_eq!(page["url"], "https://wiki.hypr.land/");
    assert_eq!(page["bookmarked"], true);
    assert_eq!(page["visitedCount"], 17);
    assert_eq!(page["lastVisitedMs"], 1_700_000_010_000i64);
    assert!(!page["folderPath"].as_array().unwrap().is_empty());
    assert_eq!(page["sources"].as_array().unwrap().len(), 2);

    let summary = res["sourceSummary"].as_array().unwrap();
    let cr_count = summary
        .iter()
        .find(|s| s["browserId"] == "chromium")
        .unwrap()["count"]
        .as_u64()
        .unwrap();
    let fx_count = summary
        .iter()
        .find(|s| s["browserId"] == "firefox")
        .unwrap()["count"]
        .as_u64()
        .unwrap();
    assert_eq!(cr_count, 2);
    assert_eq!(fx_count, 1);
}

#[test]
fn fts5_trigram_unicode_small_query_ranking_and_empty_frequent_six() {
    let (_dir, mut idx) = open_test_index();
    let fx = make_profile("fx-1", "firefox", "Firefox", "Default");
    idx.set_enabled(&fx.id, true).unwrap();

    let mut entries = vec![
        make_entry(
            "1",
            false,
            "https://hypr.land/",
            "Hyprland Home",
            2,
            Some(1000),
            &[],
        ),
        make_entry(
            "2",
            false,
            "https://docs.example.org/hypr",
            "Hypr Docs",
            5,
            Some(2000),
            &[],
        ),
        make_entry(
            "3",
            false,
            "https://other.example.org/page",
            "Something about hyprwm",
            50,
            Some(3000),
            &[],
        ),
        make_entry(
            "4",
            false,
            "https://jp.example.org/",
            "日本語ドキュメント",
            4,
            Some(4000),
            &[],
        ),
        make_entry(
            "5",
            false,
            "https://de.example.org/",
            "Überblick Seite",
            4,
            Some(4100),
            &[],
        ),
        make_entry(
            "6",
            false,
            "https://quote.example.org/",
            "Test \"quoted\" AND OR * syntax",
            4,
            Some(4200),
            &[],
        ),
    ];

    for i in 1..=8 {
        entries.push(make_entry(
            &format!("host-{i}"),
            false,
            &format!("https://site{i}.example.net/"),
            &format!("Site {i}"),
            i * 10,
            Some(10_000 + i * 100),
            &[],
        ));
    }

    idx.replace(&fx, entries).unwrap();

    // Event dedup + ranking boost from non-private opens
    let docs_url = Url::parse("https://docs.example.org/hypr").unwrap();
    idx.record_open_at(&docs_url, Some(&fx.id), "same-evt", "", 15_000)
        .unwrap();
    idx.record_open_at(&docs_url, Some(&fx.id), "same-evt", "", 15_500)
        .unwrap();
    let open_rows: i64 = idx
        .conn
        .query_row("SELECT COUNT(*) FROM launcher_opens", [], |r| r.get(0))
        .unwrap();
    assert_eq!(open_rows, 1);

    let ranked = idx
        .search_at(
            Search {
                query: "hypr",
                engine_id: None,
                profile_ids: None,
                limit: 10,
            },
            false,
            16_000,
        )
        .unwrap();
    let pages = ranked["groups"][0]["items"].as_array().unwrap();
    assert_eq!(pages[0]["title"], "Hypr Docs");
    assert_eq!(pages[1]["hostname"], "hypr.land");
    assert!(pages[0]["score"].as_f64() > pages[2]["score"].as_f64());

    // FTS5 special characters escaped safely
    let escaped = idx
        .search_at(
            Search {
                query: "\"quoted\" AND",
                engine_id: None,
                profile_ids: None,
                limit: 10,
            },
            false,
            16_000,
        )
        .unwrap();
    assert_eq!(escaped["matchedCount"], 1);

    // Unicode small query (<3 chars): CJK & mixed-case Unicode
    let cjk = idx
        .search_at(
            Search {
                query: "日本",
                engine_id: None,
                profile_ids: None,
                limit: 10,
            },
            false,
            16_000,
        )
        .unwrap();
    assert_eq!(cjk["matchedCount"], 1);

    let umlaut = idx
        .search_at(
            Search {
                query: "üb",
                engine_id: None,
                profile_ids: None,
                limit: 10,
            },
            false,
            16_000,
        )
        .unwrap();
    assert_eq!(umlaut["matchedCount"], 1);

    // Empty query returns max 6 frequentSites + recent
    let empty = idx
        .search_at(
            Search {
                query: "",
                engine_id: None,
                profile_ids: None,
                limit: 10,
            },
            false,
            16_000,
        )
        .unwrap();
    let freq = empty["frequentSites"].as_array().unwrap();
    assert_eq!(freq.len(), 6);
    assert!(freq[0]["representativeUrl"].is_string());
    assert!(freq[0]["origin"].is_string());
    let recent = empty["recent"].as_array().unwrap();
    assert!(!recent.is_empty());
    assert!(recent[0]["lastVisitedMs"].as_i64() >= recent[1]["lastVisitedMs"].as_i64());
}

#[test]
fn url_mode_same_host_history_fill_and_lookalike_exclusion() {
    let (_dir, mut idx) = open_test_index();
    let fx = make_profile("fx-1", "firefox", "Firefox", "Default");
    idx.set_enabled(&fx.id, true).unwrap();
    idx.replace(
        &fx,
        vec![
            make_entry(
                "1",
                false,
                "https://docs.rs/tokio",
                "Tokio Docs",
                4,
                Some(10_000),
                &[],
            ),
            make_entry(
                "2",
                false,
                "https://docs.rs/serde",
                "Serde Docs",
                20,
                Some(20_000),
                &[],
            ),
            make_entry(
                "3",
                false,
                "https://api.docs.rs/hyper",
                "Hyper API",
                2,
                Some(15_000),
                &[],
            ),
            make_entry(
                "4",
                false,
                "https://docs.rs.evil.org/tokio-phish",
                "Evil Phish",
                999,
                Some(99_000),
                &[],
            ),
            make_entry(
                "5",
                false,
                "https://docs.rs/axum",
                "Axum Docs",
                1,
                Some(5_000),
                &[],
            ),
        ],
    )
    .unwrap();

    // Real text match ("tokio") comes first, filled with recent same-host/domain history up to limit=3;
    // completion and matches exclude lookalike host docs.rs.evil.org.
    let partial = idx
        .search_at(
            Search {
                query: "docs.rs/tok",
                engine_id: None,
                profile_ids: None,
                limit: 3,
            },
            false,
            25_000,
        )
        .unwrap();
    assert_eq!(partial["input"]["kind"], "url");
    assert_eq!(
        partial["input"]["directNavigationTarget"],
        "https://docs.rs/tok"
    );
    assert_eq!(
        partial["input"]["completion"]["suggestedUrl"],
        "https://docs.rs/tokio"
    );
    let urls: Vec<&str> = partial["groups"][0]["items"]
        .as_array()
        .unwrap()
        .iter()
        .map(|item| item["url"].as_str().unwrap())
        .collect();
    assert_eq!(
        urls,
        vec![
            "https://docs.rs/tokio",
            "https://docs.rs/serde",
            "https://api.docs.rs/hyper",
        ]
    );

    assert_eq!(partial["matchedCount"], 1);
    assert_eq!(partial["groups"][0]["items"][1]["score"], 0.0);

    // Domain-only prefix must not complete or match lookalike docs.rs.evil.org
    let host_only = idx
        .search_at(
            Search {
                query: "docs.rs",
                engine_id: None,
                profile_ids: None,
                limit: 10,
            },
            false,
            25_000,
        )
        .unwrap();
    assert_eq!(
        host_only["input"]["completion"]["suggestedUrl"],
        "https://docs.rs/serde"
    );
    assert!(
        host_only["groups"][0]["items"]
            .as_array()
            .unwrap()
            .iter()
            .all(|item| item["hostname"] != "docs.rs.evil.org")
    );

    // Unmatched path still retains direct target and fills recent same-host history
    let no_text_match = idx
        .search_at(
            Search {
                query: "docs.rs/nonexistent",
                engine_id: None,
                profile_ids: None,
                limit: 2,
            },
            false,
            25_000,
        )
        .unwrap();
    assert_eq!(
        no_text_match["input"]["directNavigationTarget"],
        "https://docs.rs/nonexistent"
    );
    assert_eq!(no_text_match["input"]["completion"], Value::Null);
    let filled_urls: Vec<&str> = no_text_match["groups"][0]["items"]
        .as_array()
        .unwrap()
        .iter()
        .map(|item| item["url"].as_str().unwrap())
        .collect();
    assert_eq!(
        filled_urls,
        vec!["https://docs.rs/serde", "https://api.docs.rs/hyper"]
    );
}

#[test]
fn scores_path_host_title_query_fields_and_penalizes_engine_results() {
    let (_dir, mut idx) = open_test_index();
    let profile = make_profile("profile", "chromium", "Chromium", "Default");
    let now = 1_700_000_000_000;
    idx.set_enabled(&profile.id, true).unwrap();
    idx.replace(
        &profile,
        [
            (
                "https://www.google.com/search?q=widgets",
                "widgets - Google Search",
                12,
            ),
            (
                "https://google.example/search?q=WIDGETS",
                "widgets - Google Search",
                2,
            ),
            ("https://guide.example/manual/widgets", "User Guide", 5),
            ("https://prefix.example/", "Widgets Handbook", 0),
            ("https://www.widgets.example/", "Tools", 4),
            ("https://query.example/?keyword=widgets", "Reference", 40),
        ]
        .into_iter()
        .enumerate()
        .map(|(i, (url, title, visits))| {
            make_entry(
                &i.to_string(),
                false,
                url,
                title,
                visits,
                (visits > 0).then_some(now),
                &[],
            )
        })
        .collect(),
    )
    .unwrap();

    let result = idx
        .search_at(
            Search {
                query: "widgets",
                engine_id: None,
                profile_ids: None,
                limit: 10,
            },
            false,
            now,
        )
        .unwrap();
    let pages = result["groups"][0]["items"].as_array().unwrap();
    assert_eq!(result["matchedCount"], 5);
    assert_eq!(pages[0]["hostname"], "www.widgets.example");
    assert_eq!(pages[1]["url"], "https://guide.example/manual/widgets");
    assert_eq!(pages[2]["url"], "https://prefix.example/");
    assert_eq!(pages[3]["visitedCount"], 14);
    assert_eq!(pages[4]["hostname"], "query.example");
    assert!(
        pages
            .windows(2)
            .all(|pair| pair[0]["score"].as_f64() > pair[1]["score"].as_f64())
    );
}

#[test]
fn variants_merge_tracking_and_fragments_but_preserve_routes_and_count_distinct_history() {
    let (_dir, mut idx) = open_test_index();
    let profile = make_profile("profile", "chromium", "Chromium", "Default");
    let now = 1_700_000_000_000;
    idx.set_enabled(&profile.id, true).unwrap();
    idx.replace(&profile, vec![
        make_entry("a", false, "https://site.example/manual", "Manual", 4, Some(now), &[]),
        make_entry("duplicate", false, "https://site.example/manual", "Manual", 3, Some(now), &[]),
        make_entry("b", false, "http://www.site.example/manual/?utm_source=sample&gclid=1&fbclid=2&msclkid=3#intro", "Manual", 4, Some(now), &[]),
        make_entry("c", false, "https://site.example/manual#/route", "Manual", 1, Some(now), &[]),
        make_entry("d", false, "https://site.example/manual#!route", "Manual", 1, Some(now), &[]),
        make_entry("e", false, "https://site.example/manual?edition=2", "Manual", 1, Some(now), &[]),
    ]).unwrap();

    let result = idx
        .search_at(
            Search {
                query: "manual",
                engine_id: None,
                profile_ids: None,
                limit: 10,
            },
            false,
            now,
        )
        .unwrap();
    let pages = result["groups"][0]["items"].as_array().unwrap();
    assert_eq!(result["matchedCount"], 3);
    assert_eq!(pages[0]["url"], "https://site.example/manual");
    assert_eq!(pages[0]["visitedCount"], 8);
    assert!(
        pages
            .iter()
            .any(|page| page["url"] == "https://site.example/manual#/route")
    );
    assert!(
        pages
            .iter()
            .any(|page| page["url"] == "https://site.example/manual#!route")
    );
}

#[test]
fn text_search_collapses_query_variants_with_the_same_page_identity() {
    let (_dir, mut idx) = open_test_index();
    let profile = make_profile("profile", "chromium", "Chromium", "Default");
    let now = 1_700_000_000_000;
    let best = "https://docs.example/guide?tab=2";
    let duplicate = "https://docs.example/guide/?tab=1";
    let other_title = "https://docs.example/guide?tab=3";
    let bookmark = "https://docs.example/guide?tab=4";
    let other_path = "https://docs.example/guide/chapter";
    let route = "https://docs.example/guide?tab=1#/chapter";

    idx.set_enabled(&profile.id, true).unwrap();
    idx.replace(
        &profile,
        [
            (duplicate, "USER GUIDE", 1, false),
            (best, "User Guide", 20, false),
            (other_title, "Reference Guide", 1, false),
            (bookmark, "User Guide", 0, true),
            (other_path, "User Guide", 1, false),
            (route, "User Guide", 1, false),
        ]
        .into_iter()
        .enumerate()
        .map(|(i, (url, title, visits, bookmarked))| {
            make_entry(
                &i.to_string(),
                bookmarked,
                url,
                title,
                visits,
                (visits > 0).then_some(now),
                &[],
            )
        })
        .collect(),
    )
    .unwrap();

    let search = |query| {
        idx.search_at(
            Search {
                query,
                engine_id: None,
                profile_ids: None,
                limit: 10,
            },
            false,
            now,
        )
        .unwrap()
    };
    let result = search("guide");
    let pages = result["groups"][0]["items"].as_array().unwrap();
    assert_eq!(result["matchedCount"], 5);
    assert_eq!(pages[0]["url"], best);
    assert_eq!(pages[0]["visitedCount"], 20);
    for url in [other_title, bookmark, other_path, route] {
        assert!(pages.iter().any(|page| page["url"] == url), "{url}");
    }

    let typed = search("https://docs.example/guide");
    assert_eq!(typed["matchedCount"], 6);
    let pages = typed["groups"][0]["items"].as_array().unwrap();
    for url in [best, duplicate] {
        assert!(pages.iter().any(|page| page["url"] == url), "{url}");
    }
}

#[test]
fn repeated_opens_for_same_query_lift_variant_after_one_open_stays_below_path_match() {
    let (_dir, mut idx) = open_test_index();
    let profile = make_profile("profile", "chromium", "Chromium", "Default");
    let now = 1_700_000_000_000;
    idx.set_enabled(&profile.id, true).unwrap();
    idx.replace(
        &profile,
        vec![
            make_entry(
                "a",
                false,
                "https://reference.example/widgets",
                "Reference",
                4,
                Some(now),
                &[],
            ),
            make_entry(
                "b",
                false,
                "https://tools.example/",
                "interwidgeting",
                0,
                None,
                &[],
            ),
        ],
    )
    .unwrap();

    let search = |idx: &super::Index| {
        idx.search_at(
            Search {
                query: "widget",
                engine_id: None,
                profile_ids: None,
                limit: 10,
            },
            false,
            now,
        )
        .unwrap()
    };
    let picked = Url::parse("http://www.tools.example/?utm_source=launcher").unwrap();
    idx.record_open_at(&picked, Some(&profile.id), "first", " WIDGET ", now)
        .unwrap();
    assert_eq!(
        search(&idx)["groups"][0]["items"][0]["hostname"],
        "reference.example"
    );
    for i in 0..5 {
        idx.record_open_at(
            &picked,
            Some(&profile.id),
            &format!("pick-{i}"),
            "widget",
            now,
        )
        .unwrap();
    }
    assert_eq!(
        search(&idx)["groups"][0]["items"][0]["hostname"],
        "tools.example"
    );
}
