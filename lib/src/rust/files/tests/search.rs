use base64::{
    Engine,
    engine::general_purpose::{STANDARD, URL_SAFE_NO_PAD},
};
use serde_json::{Value, json};
use std::ffi::OsString;
use std::fs;
use std::io::{BufRead, BufReader, Write};
use std::os::unix::ffi::OsStringExt;
use std::os::unix::fs::{PermissionsExt, symlink};
use std::path::Path;
use std::process::{Command, Stdio};

fn request(home: &Path, mut request: Value) -> Value {
    request["op"] = json!("search");
    send(home, request)
}

fn send(home: &Path, request: Value) -> Value {
    let response = replies(home, request).pop().unwrap();
    assert_eq!(response["id"], 1);
    assert!(response["error"].is_null(), "{response}");
    response["data"].clone()
}

fn replies(home: &Path, mut request: Value) -> Vec<Value> {
    request["id"] = json!(1);
    if request["preferences"]["files-search"]["roots"].is_null() {
        request["preferences"]["files-search"]["roots"] = json!([home]);
    }
    let mut child = Command::new(env!("CARGO_BIN_EXE_remya-launcher-files"))
        .arg("--stdio")
        .env("HOME", home)
        .env("XDG_CONFIG_HOME", home.join(".config"))
        .env("XDG_STATE_HOME", home.join(".state"))
        .env("XDG_CACHE_HOME", home.join(".cache"))
        .env("XDG_DATA_HOME", home.join(".data"))
        .env("XDG_RUNTIME_DIR", home.join(".runtime"))
        .env(
            "PATH",
            format!("{}:/usr/bin:/bin", home.join("bin").display()),
        )
        .env("DBUS_SESSION_BUS_ADDRESS", "unix:path=/nonexistent")
        .env("GIO_USE_VFS", "local")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    writeln!(child.stdin.take().unwrap(), "{request}").unwrap();
    let responses = BufReader::new(child.stdout.take().unwrap())
        .lines()
        .map(|line| serde_json::from_str::<Value>(&line.unwrap()).unwrap())
        .collect();
    assert!(child.wait().unwrap().success());
    responses
}

#[test]
fn path_and_content_search_report_pin_state() {
    let tmp = tempfile::tempdir().unwrap();
    let home = tmp.path();
    fs::write(home.join("report.txt"), "first needle\nsecond needle\n").unwrap();
    let path = request(home, json!({"query":"~/report"}));
    let id = path["entries"][0]["id"].as_str().unwrap();
    assert!(path["entries"][0].get("pinned").is_none());
    assert!(!home.join(".data").exists());
    send(home, json!({"op":"history.pin","entryId":id}));

    for query in ["~/report", "rg needle"] {
        let result = request(home, json!({"query":query}));
        assert_eq!(result["entries"][0]["id"], id);
        assert_eq!(result["entries"][0]["group"], "results");
        assert_eq!(result["entries"][0]["pinned"], true);
        assert_eq!(result["entries"][0]["score"], 0.0);
    }

    send(home, json!({"op":"history.unpin","entryId":id}));
    let result = request(home, json!({"query":"rg needle"}));
    assert!(result["entries"][0].get("pinned").is_none());
}

#[test]
fn preview_keeps_search_line_controls() {
    let tmp = tempfile::tempdir().unwrap();
    let home = tmp.path();
    let text = home.join("report.txt");
    fs::write(&text, format!("{}needle\n", "line\n".repeat(9))).unwrap();
    let result = request(home, json!({"query":"rg needle"}));
    let hit = &result["entries"][0];
    let mut preview = json!({
        "op":"preview", "entryId": hit["id"], "version": hit["version"], "line": hit["line"]
    });
    let selected = send(home, preview.clone());
    assert_eq!(selected["kind"], "text");
    assert_eq!(selected["startLine"], 7);
    assert_eq!(selected["selectedLine"], 10);
    assert_eq!(selected["version"], hit["version"]);
    preview["preferences"]["files-preview"]["show_preview"] = json!(false);
    assert_eq!(send(home, preview.clone())["kind"], "metadata");
    preview["preferences"]["files-preview"] = json!({"text_max_bytes":1});
    assert_eq!(send(home, preview.clone())["kind"], "metadata");
    fs::write(&text, "changed").unwrap();
    assert_eq!(
        replies(home, preview)[0]["error"],
        "File changed. Refresh and try again."
    );
}

#[test]
fn preview_renders_raster_and_vector_files_with_the_same_limits() {
    let tmp = tempfile::tempdir().unwrap();
    let home = tmp.path();
    let webp = STANDARD
        .decode("UklGRjwAAABXRUJQVlA4IDAAAADQAQCdASoCAAEAAgA0JaACdLoB+AADsAD+8MQL/yC5YXXI1/8gP+QH/ID/+PIAAAA=")
        .unwrap();
    let svg = br#"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 2 1"><rect width="2" height="1"/></svg>"#;
    for (name, content) in [
        ("image.webp", webp.as_slice()),
        ("image.SVG", svg.as_slice()),
    ] {
        let image = home.join(name);
        fs::write(&image, content).unwrap();
        let mut request = json!({"op":"preview", "entryId": URL_SAFE_NO_PAD.encode(image.as_os_str().as_encoded_bytes())});
        let preview = send(home, request.clone());
        assert_eq!(preview["kind"], "image", "{preview}");
        assert_eq!(preview["width"], 2);
        assert_eq!(preview["height"], 1);
        let png = STANDARD
            .decode(preview["imageBase64"].as_str().unwrap())
            .unwrap();
        assert!(png.starts_with(b"\x89PNG\r\n\x1a\n"));
        request["preferences"]["files-preview"]["image_max_bytes"] = json!(1);
        assert_eq!(send(home, request)["kind"], "metadata");
    }
}

#[test]
fn names_ignore_content_and_byte_ids() {
    let tmp = tempfile::tempdir().unwrap();
    let home = tmp.path();
    for sub in ["bar/docs", ".ssh", "vault[2]", "skipped"] {
        fs::create_dir_all(home.join(sub)).unwrap();
    }
    fs::write(home.join(".gitignore"), "skipped/\n").unwrap();
    for file in [
        "bar/docs/spec.tar.gz",
        ".ssh/spec.tar.gz",
        "vault[2]/spec.tar.gz",
        "skipped/spec.tar.gz",
    ] {
        fs::write(home.join(file), "first needle\nsecond needle\n").unwrap();
    }
    symlink(home.join(".ssh/spec.tar.gz"), home.join("visible-link")).unwrap();
    let prefs = json!({"files-search":{"exclusions":[home.join("vault[2]")],"show_hidden":true}});
    let out = request(
        home,
        json!({"query":"bar/docs spc ext:tar.gz type:file","preferences":prefs}),
    );
    assert_eq!(out["entries"].as_array().unwrap().len(), 1, "{out}");
    assert_eq!(out["entries"][0]["name"], "spec.tar.gz");
    let out = request(home, json!({"query":"rg needle","preferences":prefs}));
    assert_eq!(out["entries"].as_array().unwrap().len(), 1, "{out}");
    assert_eq!(out["entries"][0]["hitCount"], 2);
    assert_eq!(out["entries"][0]["hits"][1]["line"], 2);
    assert_eq!(out["entries"][0]["hits"][1]["snippet"], "second needle");
    let byte_root = home.join("byte-ids");
    fs::create_dir(&byte_root).unwrap();
    for b in [0xfe, 0xff] {
        fs::write(byte_root.join(OsString::from_vec(vec![b'a', b'b', b])), []).unwrap();
    }
    let out = request(
        home,
        json!({"query":"in:~/byte-ids ab","preferences":{"files-search":{"roots":[byte_root]}}}),
    );
    let entries = out["entries"].as_array().unwrap();
    assert_eq!(entries.len(), 2, "{out}");
    assert_eq!(entries[0]["path"], entries[1]["path"]);
    assert_ne!(entries[0]["id"], entries[1]["id"]);
    assert!(entries.iter().all(|entry| entry["completion"].is_null()));
}

#[test]
fn path_completion_creation_and_real_places() {
    let tmp = tempfile::tempdir().unwrap();
    let home = tmp.path();
    fs::create_dir_all(home.join(".config")).unwrap();
    fs::create_dir(home.join("Reports")).unwrap();
    fs::write(
        home.join(".config/user-dirs.dirs"),
        "XDG_DOCUMENTS_DIR=\"$HOME/Reports\"\n",
    )
    .unwrap();
    for n in ["file10", "file2", ".dot"] {
        fs::write(home.join(n), []).unwrap();
    }
    let empty = request(home, json!({"query":""}));
    assert!(
        empty["entries"]
            .as_array()
            .unwrap()
            .iter()
            .any(|e| e["name"] == "Home")
    );
    assert!(
        empty["entries"]
            .as_array()
            .unwrap()
            .iter()
            .any(|e| e["name"] == "Reports")
    );
    let bookmarked = home.join("Archive");
    fs::create_dir(&bookmarked).unwrap();
    fs::create_dir_all(home.join(".config/gtk-3.0")).unwrap();
    fs::write(
        home.join(".config/gtk-3.0/bookmarks"),
        format!(
            "{} Quarterly Reports\n",
            url::Url::from_file_path(bookmarked).unwrap()
        ),
    )
    .unwrap();
    let place = request(home, json!({"query":"quarterly reports"}));
    assert_eq!(place["entries"][0]["name"], "Quarterly Reports");
    assert_eq!(place["entries"][0]["group"], "places");
    let path = request(home, json!({"query":"~/file"}));
    assert_eq!(path["entries"][0]["name"], "file2");
    let dots = request(home, json!({"query":"~/."}));
    assert!(
        dots["entries"]
            .as_array()
            .unwrap()
            .iter()
            .any(|e| e["name"] == ".dot")
    );
    let literal = "folder with  two spaces and \"quotes\"";
    fs::create_dir(home.join(literal)).unwrap();
    fs::write(home.join(literal).join("draft.md"), []).unwrap();
    fs::write(home.join(literal).join("draft.txt"), []).unwrap();
    let spaced = request(
        home,
        json!({"query":format!("~/{literal}/"),"filters":["ext:md"]}),
    );
    assert_eq!(spaced["entries"].as_array().unwrap().len(), 1);
    assert_eq!(spaced["entries"][0]["name"], "draft.md");
    let unfinished = request(home, json!({"query":"size:>oops"}));
    assert!(unfinished["diagnostic"].is_string());
    let create = request(home, json!({"query":"~/brand new/nested/leaf/"}));
    assert_eq!(create["createName"], "leaf");
    assert_eq!(create["createRelative"], "brand new/nested/leaf");
    assert_eq!(create["createAncestors"], json!(["brand new", "nested"]));
    assert_eq!(create["createDirectoryOnly"], true);
    assert!(create["directoryVersion"].is_string());
    assert!(!home.join("brand new").exists());
}

fn history_dir(home: &Path) -> std::path::PathBuf {
    home.join(".data/remya/launcher/files")
}

fn write_book(book: &Path, entries: &[(&Path, u32, bool)]) {
    fs::create_dir_all(book.parent().unwrap()).unwrap();
    let mut xbel = String::from(
        r#"<?xml version="1.0"?><xbel version="1.0" xmlns:bookmark="http://www.freedesktop.org/standards/desktop-bookmarks">"#,
    );
    for (path, visits, private) in entries {
        let uri = url::Url::from_file_path(path).unwrap();
        let private = if *private { "<bookmark:private/>" } else { "" };
        xbel.push_str(&format!(
            r#"<bookmark href="{uri}" visited="2090-01-01T00:00:00Z"><info><metadata owner="http://freedesktop.org"><bookmark:applications><bookmark:application name="top.remya.launcher" exec="launcher" count="{visits}" modified="2090-01-01T00:00:00Z"/></bookmark:applications>{private}</metadata></info></bookmark>"#
        ));
    }
    xbel.push_str("</xbel>");
    fs::write(book, xbel).unwrap();
}

fn fake_program(path: &Path, script: &str) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, script).unwrap();
    fs::set_permissions(path, fs::Permissions::from_mode(0o700)).unwrap();
}

fn entry_paths(result: &Value) -> Vec<&str> {
    result["entries"]
        .as_array()
        .unwrap()
        .iter()
        .map(|entry| entry["path"].as_str().unwrap())
        .collect()
}

fn id(path: &Path) -> String {
    URL_SAFE_NO_PAD.encode(path.as_os_str().as_encoded_bytes())
}

#[test]
fn history_recalls_outside_roots_and_validates_candidates() {
    let temp = tempfile::tempdir().unwrap();
    let home = temp.path();
    let scan = home.join("scan");
    let walked = scan.join("target");
    let xbel = home.join("known/target");
    let zoxide = home.join("provider/target");
    let hidden = home.join(".hidden/target");
    let hidden_file = hidden.with_file_name("target-file");
    let excluded = home.join("excluded/target");
    let sensitive = home.join(".ssh/target");
    let private = home.join("private/target");
    let forgotten = home.join("forgotten/target");
    let missing = home.join("missing/target");
    let alias = scan.join("target-alias");
    let walked_alias = scan.join("target-link");
    for path in [
        &walked, &xbel, &zoxide, &hidden, &excluded, &sensitive, &private, &forgotten,
    ] {
        fs::create_dir_all(path).unwrap();
    }
    fs::write(&hidden_file, []).unwrap();
    symlink(&zoxide, &alias).unwrap();
    symlink(&zoxide, &walked_alias).unwrap();
    let weak_pin = scan.join("retarget");
    fs::write(&weak_pin, []).unwrap();
    send(home, json!({"op":"history.pin","entryId":id(&weak_pin)}));
    send(
        home,
        json!({"op":"history.forget","entryId":id(&forgotten)}),
    );

    write_book(
        &history_dir(home).join("directories.xbel"),
        &[
            (&xbel, 25, false),
            (&hidden, 8, false),
            (&missing, 50, false),
        ],
    );
    write_book(
        &history_dir(home).join("files.xbel"),
        &[(&hidden_file, 50, false)],
    );
    write_book(
        &home.join(".data/recently-used.xbel"),
        &[(&private, 50, true)],
    );
    fake_program(
        &home.join("bin/zoxide"),
        "#!/bin/sh\ncase \"$1\" in\n--version) printf 'zoxide 0.11.0\\n';;\nquery) /bin/cat \"$HOME/zoxide.rows\";;\n*) exit 1;;\nesac\n",
    );
    let zoxide_rows = [
        (40, &zoxide),
        (60, &alias),
        (1000, &excluded),
        (1000, &sensitive),
        (1000, &forgotten),
        (1000, &missing),
    ]
    .into_iter()
    .map(|(score, path)| format!(" {score} {}\n", path.display()))
    .collect::<String>();
    fs::write(home.join("zoxide.rows"), zoxide_rows).unwrap();

    let mut prefs = json!({
        "files-search":{"roots":[scan],"exclusions":[excluded.parent().unwrap()]},
        "files-history":{"enabled":true,"external_enabled":true,"read_system_xbel":true,
            "file_provider":"xbel","directory_provider":"zoxide","external_write_mode":"read_only"}
    });
    let batches = replies(
        home,
        json!({"op":"search","query":"target","preferences":prefs}),
    );
    let seeds = &batches[0]["data"];
    assert_eq!(seeds["done"], false);
    assert_eq!(
        entry_paths(seeds),
        [&zoxide, &xbel, &hidden, &weak_pin].map(|p| p.to_str().unwrap())
    );
    let out = &batches.last().unwrap()["data"];
    assert_eq!(out["done"], true);
    assert_eq!(
        entry_paths(out),
        [&zoxide, &xbel, &hidden, &walked, &weak_pin].map(|p| p.to_str().unwrap())
    );
    assert_eq!(out["entries"][0]["group"], "results");
    let expected = 0.9 * (1.0 + 0.6 * (60.0 / 68.0));
    assert!((out["entries"][0]["score"].as_f64().unwrap() - expected).abs() < 1e-10);
    assert_eq!(out["entries"][1]["group"], "recent");
    assert_eq!(out["entries"][4]["group"], "pinned");
    assert_eq!(out["entries"][4]["pinned"], true);
    let no_hidden = request(
        home,
        json!({"query":"target hidden:no","preferences":prefs}),
    );
    assert_eq!(
        entry_paths(&no_hidden),
        [&zoxide, &xbel, &walked, &weak_pin].map(|p| p.to_str().unwrap())
    );
    let hidden_yes = request(
        home,
        json!({"query":"target hidden:yes","preferences":prefs}),
    );
    assert!(entry_paths(&hidden_yes).contains(&hidden_file.to_str().unwrap()));
    let scoped = request(
        home,
        json!({"query":"target","filters":[format!("in:{}", scan.display())],"preferences":prefs}),
    );
    assert!(
        entry_paths(&scoped)
            .iter()
            .all(|path| Path::new(path).starts_with(&scan))
    );
    assert!(entry_paths(&scoped).contains(&walked.to_str().unwrap()));

    prefs["files-history"]["external_enabled"] = false.into();
    let local = request(home, json!({"query":"target","preferences":prefs}));
    assert_eq!(local["entries"][0]["path"], json!(xbel));
}

#[test]
fn parallel_walk_inherits_directory_habit_and_orders_overlapping_roots() {
    let temp = tempfile::tempdir().unwrap();
    let home = temp.path();
    let familiar = home.join("zz");
    for folder in ["aa", "zz", "zz/sub", "yy"] {
        fs::create_dir(home.join(folder)).unwrap();
        fs::write(home.join(folder).join("needle"), []).unwrap();
    }
    write_book(
        &history_dir(home).join("directories.xbel"),
        &[(&familiar, 12, false)],
    );
    let req = json!({"query":"needle","limit":3,"preferences":{
        "files-search":{"roots":[home,familiar]},
        "files-history":{"enabled":true},
    }});
    let first = request(home, req.clone());
    let second = request(home, req);
    assert_eq!(first["entries"], second["entries"]);
    assert_eq!(
        entry_paths(&first),
        ["zz/needle", "zz/sub/needle", "aa/needle"]
            .map(|p| home.join(p).to_string_lossy().into_owned())
    );
    assert_eq!(first["matchedCount"], 4);
    assert_eq!(first["partial"], true);
}

#[test]
fn terminal_picks_affect_ranking_and_follow_history_actions() {
    let temp = tempfile::tempdir().unwrap();
    // A random home name could itself match the one-letter query below.
    let home = &temp.path().join("home");
    fs::create_dir(home).unwrap();
    let aa = home.join("aa");
    let zz = home.join("zz");
    for folder in [&aa, &zz] {
        fs::create_dir(folder).unwrap();
        fs::write(folder.join("needle"), []).unwrap();
        fs::write(folder.join("notice"), []).unwrap();
    }
    let terminal = home.join("bin/terminal");
    fake_program(&terminal, "#!/bin/sh\nexit 0\n");
    let prefs = json!({"files-history":{"enabled":true,"record_local":true},
        "files-actions":{"terminal":terminal}});
    let search = |query: &str| request(home, json!({"query":query,"preferences":prefs}));
    let before = search("needle");
    assert_eq!(before["entries"][0]["path"], json!(aa.join("needle")));
    let terminal = |index: usize, query: &str| {
        let entry = &before["entries"][index];
        json!({"op":"action","action":"terminal","entryId":entry["id"],"version":entry["version"],
            "query":query,"preferences":prefs})
    };
    let no_id = send(home, terminal(1, "needle"));
    assert!(no_id.get("history").is_none());
    assert!(!history_dir(home).exists());
    let action = |index, query, operation: &str| {
        let mut req = terminal(index, query);
        req["operationId"] = operation.into();
        assert_eq!(send(home, req)["history"]["local"], "recorded");
    };
    action(0, "something else", "first");
    action(1, "  NEedle  ", "second");
    action(1, "needle", "second");
    let ranked = search("needle");
    assert_eq!(ranked["entries"][0]["path"], json!(zz.join("needle")));

    let db = rusqlite::Connection::open(history_dir(home).join("history.sqlite3")).unwrap();
    let picks = |query: &str| {
        let mut statement = db.prepare("SELECT path FROM picks WHERE query=?1").unwrap();
        statement
            .query_map([query], |row| row.get::<_, Vec<u8>>(0))
            .unwrap()
            .map(Result::unwrap)
            .collect::<Vec<_>>()
    };
    assert_eq!(
        picks("needle"),
        [zz.join("needle").as_os_str().as_encoded_bytes()]
    );
    let entry = &ranked["entries"][0];
    let renamed = send(
        home,
        json!({"op":"action","action":"rename","entryId":entry["id"],
        "version":entry["version"],"name":"needle-new","preferences":prefs}),
    );
    assert!(renamed["history"].is_null(), "{renamed}");
    assert_eq!(
        picks("needle"),
        [zz.join("needle-new").as_os_str().as_encoded_bytes()]
    );

    let compact = request(
        home,
        json!({"query":"n","compact":true,"preferences":prefs}),
    );
    let mut compact_paths = entry_paths(&compact);
    compact_paths.sort_unstable();
    assert_eq!(
        compact_paths,
        ["aa/needle", "zz/needle-new"].map(|p| home.join(p).to_string_lossy().into_owned())
    );
    assert_eq!(search("n")["matchedCount"], 4);
    send(
        home,
        json!({"op":"history.forget","entryId":renamed["entryId"],"preferences":prefs}),
    );
    assert!(picks("needle").is_empty());
    // Forgetting drops the history evidence, not the file itself.
    assert!(entry_paths(&search("needle")).contains(&zz.join("needle-new").to_str().unwrap()));
    assert_eq!(picks("something else").len(), 1);
    send(
        home,
        json!({"op":"history.clear","scope":"launcher","preferences":prefs}),
    );
    assert!(picks("something else").is_empty());
}
