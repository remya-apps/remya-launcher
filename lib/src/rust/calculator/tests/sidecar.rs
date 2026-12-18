use std::fs;
use std::io::{BufRead, BufReader, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, ChildStdin, ChildStdout, Command, Stdio};
use std::sync::atomic::{AtomicU64, Ordering};

use serde_json::{Value, json};

static NEXT_STATE: AtomicU64 = AtomicU64::new(0);

struct State(PathBuf);

impl State {
    fn new() -> Self {
        let root = std::env::temp_dir().join(format!(
            "remya-calc-test-{}-{}",
            std::process::id(),
            NEXT_STATE.fetch_add(1, Ordering::Relaxed)
        ));
        fs::create_dir(&root).unwrap();
        Self(root)
    }
}

impl Drop for State {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

struct Sidecar {
    child: Child,
    input: ChildStdin,
    output: BufReader<ChildStdout>,
    id: u64,
}

impl Sidecar {
    fn spawn(state: &Path) -> Self {
        let mut child = Command::new(env!("CARGO_BIN_EXE_remya-launcher-calculator"))
            .env("XDG_STATE_HOME", state)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .spawn()
            .unwrap();
        Self {
            input: child.stdin.take().unwrap(),
            output: BufReader::new(child.stdout.take().unwrap()),
            child,
            id: 0,
        }
    }

    fn read(&mut self) -> Value {
        let mut line = String::new();
        self.output.read_line(&mut line).unwrap();
        serde_json::from_str(&line).unwrap()
    }

    fn send(&mut self, mut fields: Value) -> String {
        self.id += 1;
        let id = format!("r{}", self.id);
        fields["v"] = json!(1);
        fields["id"] = json!(id);
        writeln!(self.input, "{fields}").unwrap();
        id
    }

    fn call(&mut self, fields: Value) -> Value {
        let id = self.send(fields);
        let response = self.read();
        assert_eq!(response["id"], id);
        response
    }

    fn ok(&mut self, fields: Value) -> Value {
        let response = self.call(fields);
        assert_eq!(response["ok"], true, "{response}");
        response["data"].clone()
    }
}

impl Drop for Sidecar {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

fn preview(revision: u64, query: &str) -> Value {
    json!({"op":"preview","scope":"calc","query":query,"revision":revision})
}

fn candidate_kinds(data: &Value) -> Vec<&str> {
    data["candidates"]
        .as_array()
        .unwrap()
        .iter()
        .map(|candidate| candidate["kind"].as_str().unwrap())
        .collect()
}

fn preview_commit(sidecar: &mut Sidecar, revision: u64, query: &str, token: &str) -> Value {
    let data = sidecar.ok(preview(revision, query));
    json!({
        "op":"commit","revision":revision,"candidateId":data["primaryCandidateId"],"idempotencyKey":token,
    })
}

fn assert_database_excludes(path: &Path, results: &[&[u8]]) {
    for path in [path.to_owned(), path.with_extension("sqlite3-wal")] {
        let data = match fs::read(path) {
            Ok(data) => data,
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => continue,
            Err(error) => panic!("{error}"),
        };
        for result in results {
            assert!(!data.windows(result.len()).any(|bytes| bytes == *result));
        }
    }
}

#[test]
fn protocol_bounds_stale_frames_and_shutdown() {
    let state = State::new();
    let mut sidecar = Sidecar::spawn(&state.0);
    writeln!(sidecar.input, r#"{{"v":2,"id":"bad","op":"hello"}}"#).unwrap();
    assert_eq!(sidecar.read()["error"]["code"], "unsupported_version");
    assert_eq!(
        sidecar.call(preview(1, "1+1"))["error"]["code"],
        "handshake_required"
    );
    assert_eq!(sidecar.ok(json!({"op":"hello"}))["protocolVersion"], 1);

    sidecar.input.write_all(b"\xff\n").unwrap();
    assert_eq!(sidecar.read()["error"]["code"], "invalid_frame");
    sidecar.input.write_all(&vec![b'x'; 65_536]).unwrap();
    writeln!(sidecar.input).unwrap();
    assert_eq!(sidecar.read()["error"]["code"], "invalid_frame");
    writeln!(sidecar.input, r#"{{"v":1,"id":"r2","op":"hello"}}"#).unwrap();
    assert_eq!(sidecar.read()["error"]["code"], "duplicate_id");
    assert_eq!(
        sidecar.call(json!({"op":"hello","unexpected":true}))["error"]["code"],
        "invalid_request"
    );

    sidecar.ok(json!({"op":"cancel","revision":4}));
    assert_eq!(
        sidecar.call(preview(3, "1+1"))["error"]["code"],
        "interrupted"
    );
    assert_eq!(
        sidecar.ok(preview(4, "1+1"))["candidates"][0]["value"]["decimal"],
        "2"
    );
    assert_eq!(
        sidecar.call(preview(4, "2+2"))["error"]["code"],
        "stale_revision"
    );

    let first = sidecar.send(preview(5, "2^(2^9999)"));
    let latest = sidecar.send(preview(6, "3pi sqrt 2"));
    let replies = [sidecar.read(), sidecar.read()];
    assert!(replies.iter().any(|reply| reply["id"] == first));
    let last = replies.iter().find(|reply| reply["id"] == latest).unwrap();
    assert_eq!(
        last["data"]["candidates"][0]["value"]["text"],
        "approx. 13.3286488145"
    );
    assert_eq!(
        last["data"]["candidates"][0]["formats"][0]["label"],
        "approx. 13.3286488145"
    );
    assert_eq!(
        last["data"]["candidates"][0]["formats"][0]["copyText"],
        "13.3286488145"
    );
    let filename = sidecar
        .ok(json!({"op":"preview","scope":"all","query":"wallpaper-1920x1080.png","revision":7}));
    assert_eq!(filename["status"], "empty");

    let completion = sidecar.ok(preview(8, "1 kilo"));
    assert_eq!(completion["status"], "completion");
    assert!(
        completion["completions"]
            .as_array()
            .unwrap()
            .iter()
            .any(|entry| entry["canonicalSymbol"] == "kWh")
    );
    let catalog = sidecar.ok(preview(9, "speed of light"));
    assert_eq!(catalog["status"], "catalog");
    assert_eq!(catalog["catalogEntries"][0]["canonicalSymbol"], "c");
    let bounded = sidecar.ok(preview(10, "1e-2147483648 kg to g"));
    assert_eq!(bounded["diagnostics"][0]["code"], "numeric_overflow");
    let radix = sidecar.ok(json!({"op":"preview","scope":"all","query":"0x1234","revision":11}));
    assert_eq!(radix["status"], "ready");
    assert!(
        radix["candidates"][0]["formats"]
            .as_array()
            .unwrap()
            .iter()
            .any(|format| format["copyText"] == "4660")
    );

    sidecar.ok(json!({"op":"shutdown"}));
    assert!(sidecar.child.wait().unwrap().success());
}

#[test]
fn explicit_modes_route_without_falling_back_to_math() {
    let state = State::new();
    let mut sidecar = Sidecar::spawn(&state.0);
    let hello = sidecar.ok(json!({"op":"hello"}));
    assert!(
        hello["capabilities"]
            .as_array()
            .unwrap()
            .contains(&json!("date"))
    );

    let query = "2025-1-1+5";
    for (index, (mode, kinds)) in [
        ("auto", &["math", "date"][..]),
        ("math", &["math"][..]),
        ("date", &["date"][..]),
        ("units", &[][..]),
        ("bits", &["programmer"][..]),
        ("currency", &[][..]),
    ]
    .into_iter()
    .enumerate()
    {
        let mut request = preview(index as u64 + 1, query);
        request["mode"] = json!(mode);
        let data = sidecar.ok(request);
        assert_eq!(candidate_kinds(&data), kinds, "{mode}: {data}");
        if kinds.is_empty() {
            assert_eq!(data["diagnostics"][0]["code"], "type_mismatch");
            assert_eq!(data["diagnostics"][0]["parameters"]["type"], mode);
        }
    }

    for (index, (query, kind, field, expected)) in [
        ("255", "programmer", "decimal", "255"),
        ("1.5", "float_format", "format", "fp32"),
        ("1e-3", "float_format", "format", "fp32"),
        ("inf", "float_format", "format", "fp32"),
        ("nan", "float_format", "format", "fp32"),
        ("1.5 as bf16", "float_format", "format", "bf16"),
    ]
    .into_iter()
    .enumerate()
    {
        let mut request = preview(index as u64 + 7, query);
        request["mode"] = json!("bits");
        let data = sidecar.ok(request);
        assert_eq!(candidate_kinds(&data), [kind], "{query}: {data}");
        assert_eq!(data["candidates"][0]["value"][field], expected);
    }

    for (index, (mode, query, error)) in [
        ("date", "1+1", "type_mismatch"),
        ("bits", "apple", "type_mismatch"),
        ("bits", "1/0", "domain_error"),
        ("currency", "10 USD to EUR", "rate_unavailable"),
        ("date", "today to", "incomplete_input"),
    ]
    .into_iter()
    .enumerate()
    {
        let mut request = preview(index as u64 + 13, query);
        request["mode"] = json!(mode);
        let data = sidecar.ok(request);
        assert_eq!(
            data["diagnostics"][0]["code"], error,
            "{mode} {query}: {data}"
        );
    }
}

#[test]
fn date_mode_accepts_parenthesized_difference_operand() {
    let state = State::new();
    let mut sidecar = Sidecar::spawn(&state.0);
    sidecar.ok(json!({"op":"hello"}));
    let mut request = preview(1, "today-(2024-03-20)");
    request["mode"] = json!("date");
    let data = sidecar.ok(request);
    assert_eq!(data["status"], "ready", "{data}");
    assert_eq!(data["candidates"][0]["value"]["tag"], "date_difference");
}

#[test]
fn all_scope_reports_missing_rates_without_an_error_status() {
    let state = State::new();
    let mut sidecar = Sidecar::spawn(&state.0);
    sidecar.ok(json!({"op":"hello"}));
    let data =
        sidecar.ok(json!({"op":"preview","scope":"all","query":"100 usd to cny","revision":1}));
    assert_eq!(data["status"], "empty", "{data}");
    assert_eq!(data["diagnostics"][0]["code"], "rate_unavailable");
    assert_eq!(
        data["diagnostics"][0]["parameters"]["reason"],
        "missing_snapshot"
    );
}

#[test]
fn auto_dates_route_and_remember_choices_by_written_date_style() {
    let state = State::new();
    let mut sidecar = Sidecar::spawn(&state.0);
    sidecar.ok(json!({"op":"hello"}));
    let loose = "2025-1-1+5";
    let padded = "2025-01-01+5";
    let mut revision = 0;
    for (query, kinds) in [
        ("2025-01-01", &["date", "math"][..]),
        (padded, &["date", "math"][..]),
        ("2025-1-1+5day", &["date"][..]),
        ("today+5", &["date"][..]),
        ("2025-12-25 - 2025-11-24", &["date"][..]),
        ("2025-11-24 to 2025-12-25", &["date"][..]),
        (loose, &["math", "date"][..]),
        ("2025/1/1", &["math", "date"][..]),
        ("1024-1-1", &["math"][..]),
        ("2025-1-1*2", &["math"][..]),
        ("2025-02-30", &["math"][..]),
        ("1+1", &["math"][..]),
        ("3pm PST in beijing", &["time_conversion"][..]),
    ] {
        revision += 1;
        let data = sidecar.ok(preview(revision, query));
        assert_eq!(candidate_kinds(&data), kinds, "{query}: {data}");
    }

    for expected_primary in ["math", "date"] {
        revision += 1;
        let data = sidecar.ok(preview(revision, loose));
        assert_eq!(data["primaryCandidateId"], expected_primary);
        sidecar.ok(json!({
            "op":"commit", "revision":revision, "candidateId":"date", "rememberChoice":true,
            "idempotencyKey":format!("loose-{revision}"),
        }));
    }
    let db = rusqlite::Connection::open(state.0.join("remya/launcher/calculator.sqlite3")).unwrap();
    assert_eq!(
        db.query_row(
            "SELECT usages FROM alias_choices WHERE alias='date_math:loose:--+'",
            [],
            |row| row.get::<_, u32>(0)
        )
        .unwrap(),
        2
    );
    revision += 1;
    let data = sidecar.ok(preview(revision, padded));
    assert_eq!(candidate_kinds(&data), ["date", "math"]);
    sidecar.ok(json!({
        "op":"commit", "revision":revision, "candidateId":"math", "rememberChoice":true,
        "idempotencyKey":"padded-math",
    }));

    for (query, primary) in [(loose, "date"), (padded, "math")] {
        revision += 1;
        assert_eq!(
            sidecar.ok(preview(revision, query))["primaryCandidateId"],
            primary
        );
    }

    revision += 1;
    let mut request = preview(revision, loose);
    request["mode"] = json!("date");
    let data = sidecar.ok(request);
    sidecar.ok(json!({
        "op":"commit", "revision":revision, "candidateId":data["primaryCandidateId"],
        "idempotencyKey":"pinned-date",
    }));
    let history = sidecar.ok(json!({"op":"historyList"}));
    let queries: Vec<_> = history["entries"]
        .as_array()
        .unwrap()
        .iter()
        .map(|entry| entry["query"].as_str().unwrap())
        .collect();
    assert_eq!(queries, ["date:2025-1-1+5", padded, loose, loose]);

    for (query, kinds) in [
        ("today + 5", &["date"][..]),
        ("today", &[][..]),
        ("now-playing", &[][..]),
        ("today show", &[][..]),
    ] {
        revision += 1;
        let mut request = preview(revision, query);
        request["scope"] = json!("all");
        assert_eq!(candidate_kinds(&sidecar.ok(request)), kinds, "{query}");
    }
}

#[test]
fn chemistry_previews_conversions_and_copies_the_selected_result() {
    let state = State::new();
    let mut sidecar = Sidecar::spawn(&state.0);
    sidecar.ok(json!({"op":"hello"}));
    let query = "372.45 pmol/L to pg/ml using 272.38 g/mol";
    let data = sidecar.ok(preview(1, query));
    let candidate = &data["candidates"][0];
    assert_eq!(data["status"], "ready", "{data}");
    assert_eq!(candidate["kind"], "chemistry_conversion");
    assert_eq!(candidate["value"]["exact"], true);
    assert_eq!(candidate["value"]["display"], "101.447931 pg/mL");
    let committed = sidecar.ok(json!({
        "op":"commit",
        "candidateId":data["primaryCandidateId"],
        "revision":1,
        "idempotencyKey":"chemistry-copy",
    }));
    assert_eq!(committed["copyText"], "101.447931 pg/mL");
    assert_eq!(
        sidecar.ok(json!({"op":"historyList"}))["entries"][0]["query"],
        query,
    );

    for (index, (input, expected)) in [
        (
            "101.447931 pg/mL to pmol/L using 272.38 g/mol",
            "372.45 pmol/L",
        ),
        ("2 mmol to mg using 18 g/mol", "36 mg"),
        ("36 mg to mmol using 18 g/mol", "2 mmol"),
        ("1e3 umol/L to mmol/L", "1 mmol/L"),
        ("1e3 μmol/L to mmol/L", "1 mmol/L"),
        ("1e3 µmol/L to mmol/L", "1 mmol/L"),
        ("1 pmol/L to mol/L", "0.000000000001 mol/L"),
        ("1e-60 mol to g using 18 g/mol", "1.8e-59 g"),
    ]
    .into_iter()
    .enumerate()
    {
        let data = sidecar.ok(preview(index as u64 + 2, input));
        assert_eq!(data["status"], "ready", "{input}: {data}");
        assert_eq!(
            data["candidates"][0]["value"]["display"], expected,
            "{input}"
        );
    }

    for (revision, (input, expected)) in (10..).zip([
        ("molar mass H₂O", 18.015),
        ("molar mass Ca(OH)2", 74.093),
        ("molar mass CuSO4·5H2O", 249.68),
        ("2 mmol to mg using NaCl", 116.88),
        ("1 mol*deg/rad to g using 1 g/mol", 0.017453293),
    ]) {
        let data = sidecar.ok(preview(revision, input));
        let candidate = &data["candidates"][0];
        assert_eq!(data["status"], "ready", "{input}: {data}");
        assert_eq!(candidate["value"]["exact"], false);
        let display = candidate["value"]["display"].as_str().unwrap();
        let decimal: f64 = display
            .strip_prefix("approx. ")
            .unwrap()
            .split_whitespace()
            .next()
            .unwrap()
            .parse()
            .unwrap();
        let tolerance = if expected < 1.0 { 1e-9 } else { 0.02 };
        assert!((decimal - expected).abs() < tolerance, "{input}: {display}");
        assert!(
            !candidate["formats"][0]["copyText"]
                .as_str()
                .unwrap()
                .starts_with("approx.")
        );
    }

    let mut all = preview(15, query);
    all["scope"] = json!("all");
    assert_eq!(sidecar.ok(all)["status"], "ready");
    let mut standalone_all = preview(16, "molar mass H2O");
    standalone_all["scope"] = json!("all");
    assert_eq!(sidecar.ok(standalone_all)["status"], "empty");
}

#[test]
fn chemistry_requires_molar_mass_and_preserves_the_millilitre_alias() {
    let state = State::new();
    let mut sidecar = Sidecar::spawn(&state.0);
    sidecar.ok(json!({"op":"hello"}));
    let query = "372.45 pmol/L to pg/ml";
    let data = sidecar.ok(preview(1, query));
    assert_eq!(data["status"], "invalid", "{data}");
    let diagnostic = &data["diagnostics"][0];
    assert_eq!(diagnostic["code"], "molar_mass_required");
    let end = query.encode_utf16().count();
    assert_eq!(
        diagnostic["suggestions"][0]["replacement"],
        json!({"startUtf16":end,"endUtf16":end,"text":" using "}),
    );
    for (revision, input) in [(2, query), (3, "2 mmol to mg using Na")] {
        let result = sidecar.ok(json!({
            "op":"complete",
            "query":input,
            "cursorUtf16":input.encode_utf16().count(),
            "revision":revision,
        }));
        assert_eq!(result["completions"], json!([]), "{input}");
    }
    let mut all = preview(4, query);
    all["scope"] = json!("all");
    let data = sidecar.ok(all);
    assert_eq!(data["status"], "empty");
    assert_eq!(data["diagnostics"], json!([]));

    for (revision, (input, code)) in (5..).zip([
        ("2 mmol to mg using", "molar_mass_missing_value"),
        ("2 mmol to mg using Nacl", "invalid_chemical_formula"),
        ("2 mmol to mg using H0O", "invalid_chemical_formula"),
        ("2 mmol to mg using 0 g/mol", "invalid_molar_mass"),
        ("2 mmol to mg using -18 g/mol", "invalid_molar_mass"),
        ("2 mmol to mg using ++18 g/mol", "invalid_molar_mass"),
        ("2 mmol to mg using .+18 g/mol", "invalid_molar_mass"),
        ("2 mmol to mg using 18 g/L", "invalid_molar_mass"),
        ("2 mmol to mg using NaN g/mol", "invalid_molar_mass"),
        ("1 m to cm using H2O", "incompatible_molar_mass_conversion"),
    ]) {
        let data = sidecar.ok(preview(revision, input));
        assert_eq!(data["status"], "invalid", "{input}: {data}");
        assert_eq!(data["diagnostics"][0]["code"], code, "{input}");
    }
}

#[test]
fn durable_idempotency_variable_isolation_and_history() {
    let state = State::new();
    let mut sidecar = Sidecar::spawn(&state.0);
    sidecar.ok(json!({"op":"hello"}));
    for revision in 1..=1000 {
        sidecar.ok(preview(revision, "userx=2"));
    }
    assert_eq!(
        sidecar.ok(json!({"op":"historyList"}))["entries"],
        json!([])
    );
    assert_eq!(
        sidecar.ok(json!({"op":"variablesList"}))["entries"],
        json!([])
    );
    assert_eq!(sidecar.ok(preview(1001, "userx"))["candidates"], json!([]));

    sidecar
        .ok(json!({"op":"saveVariable","name":"userx","expression":"2","idempotencyKey":"var1"}));
    sidecar.ok(
        json!({"op":"saveVariable","name":"usery","expression":"userx+1","idempotencyKey":"var2"}),
    );
    let cyclic = sidecar.call(
        json!({"op":"saveVariable","name":"userx","expression":"usery","idempotencyKey":"var3"}),
    );
    assert_eq!(cyclic["error"]["code"], "variable_cycle");
    assert_eq!(
        sidecar.call(
            json!({"op":"saveVariable","name":"pi","expression":"2","idempotencyKey":"var4"})
        )["error"]["code"],
        "invalid_variable"
    );
    let data = sidecar.ok(preview(1002, "usery+1"));
    assert_eq!(data["candidates"][0]["value"]["text"], "4");

    let candidate = &data["primaryCandidateId"];
    let stale = sidecar.call(
        json!({"op":"commit","candidateId":candidate,"revision":1001,"idempotencyKey":"stale"}),
    );
    assert_eq!(stale["error"]["code"], "stale_revision");
    let request =
        json!({"op":"commit","candidateId":candidate,"revision":1002,"idempotencyKey":"commit1"});
    let committed = sidecar.ok(request.clone());
    assert_eq!(committed["copyText"], "4");
    assert_eq!(sidecar.ok(request.clone()), committed);
    let hist_id = &committed["historyId"];
    sidecar.ok(json!({"op":"historyPin","historyId":hist_id,"pinned":true,"idempotencyKey":"pin"}));
    sidecar.ok(json!({"op":"shutdown"}));
    assert!(sidecar.child.wait().unwrap().success());

    let mut reopened = Sidecar::spawn(&state.0);
    reopened.ok(json!({"op":"hello"}));
    assert_eq!(reopened.ok(request.clone()), committed);
    let conflict = reopened.call(
        json!({"op":"commit","candidateId":candidate,"revision":1003,"idempotencyKey":"commit1"}),
    );
    assert_eq!(conflict["error"]["code"], "idempotency_conflict");
    let history = reopened.ok(json!({"op":"historyList"}));
    assert_eq!(history["entries"].as_array().unwrap().len(), 1);
    assert_eq!(history["entries"][0]["pinned"], true);
    assert_eq!(history["entries"][0]["query"], "usery+1");
    reopened.ok(json!({"op":"historyClear","idempotencyKey":"clear1"}));
    assert_eq!(
        reopened.ok(json!({"op":"historyList"}))["entries"],
        history["entries"]
    );
    let db = rusqlite::Connection::open(state.0.join("remya/launcher/calculator.sqlite3")).unwrap();
    let reader = db.unchecked_transaction().unwrap();
    assert_eq!(
        reader
            .query_row("SELECT count(*) FROM history", [], |row| row
                .get::<_, u32>(0))
            .unwrap(),
        1
    );
    let delete = json!({"op":"historyDelete","historyId":hist_id,"idempotencyKey":"delete1"});
    assert_eq!(reopened.ok(delete.clone())["deleted"], 1);
    drop(reader);
    assert_eq!(reopened.ok(delete)["deleted"], 1);
    assert_eq!(
        reopened.ok(json!({"op":"historyList"}))["entries"],
        json!([])
    );
    assert_eq!(
        reopened.call(request)["error"]["code"],
        "commit_result_unavailable"
    );
}

#[test]
fn history_disabled_and_retention_keep_only_bounded_commit_metadata() {
    let state = State::new();
    let mut sidecar = Sidecar::spawn(&state.0);
    sidecar.ok(json!({"op":"hello"}));
    sidecar.ok(
        json!({"op":"preferencesSet","key":"historyEnabled","value":false,"idempotencyKey":"off"}),
    );
    let private = preview_commit(&mut sidecar, 1, "864275391+1", "private");
    let saved = sidecar.ok(private.clone());
    assert_eq!(saved["copyText"], "864275392");
    assert!(saved.get("historyId").is_none());
    sidecar.ok(preview(2, "2+3"));
    assert_eq!(sidecar.ok(private.clone()), saved);
    assert_eq!(
        sidecar.ok(json!({"op":"historyList"}))["entries"],
        json!([])
    );
    sidecar.ok(json!({"op":"shutdown"}));
    assert!(sidecar.child.wait().unwrap().success());

    let path = state.0.join("remya/launcher/calculator.sqlite3");
    let db = rusqlite::Connection::open(&path).unwrap();
    let receipt: (String, Option<i64>) = db
        .query_row(
            "SELECT result,history_id FROM receipts WHERE token='private'",
            [],
            |row| Ok((row.get(0)?, row.get(1)?)),
        )
        .unwrap();
    assert_eq!(receipt, (String::new(), None));
    assert_database_excludes(&path, &[b"864275392"]);

    let mut reopened = Sidecar::spawn(&state.0);
    reopened.ok(json!({"op":"hello"}));
    reopened.ok(
        json!({"op":"preferencesSet","key":"historyEnabled","value":true,"idempotencyKey":"on"}),
    );
    reopened.ok(preview(1, "864275391+1"));
    assert_eq!(
        reopened.call(private)["error"]["code"],
        "commit_result_unavailable"
    );
    assert_eq!(
        reopened.ok(json!({"op":"historyList"}))["entries"],
        json!([])
    );

    let retained = preview_commit(&mut reopened, 2, "743829651+1", "retained");
    assert_eq!(reopened.ok(retained.clone())["copyText"], "743829652");
    db.execute("UPDATE history SET committed_at='2000-01-01T00:00:00Z'", [])
        .unwrap();
    let cleared = preview_commit(&mut reopened, 3, "362548931+1", "cleared");
    assert_eq!(reopened.ok(cleared.clone())["copyText"], "362548932");
    assert_eq!(
        reopened.call(retained)["error"]["code"],
        "commit_result_unavailable"
    );
    reopened.ok(json!({"op":"historyClear","includePinned":true,"idempotencyKey":"clear"}));
    assert_eq!(
        reopened.call(cleared)["error"]["code"],
        "commit_result_unavailable"
    );
    assert_database_excludes(&path, &[b"743829652", b"362548932"]);
}

#[test]
fn legacy_calculator_receipts_migrate_without_replay_copies() {
    let state = State::new();
    let mut sidecar = Sidecar::spawn(&state.0);
    sidecar.ok(json!({"op":"hello"}));
    let preference = json!({
        "op":"preferencesSet","key":"retentionDays","value":10,"idempotencyKey":"preference",
    });
    let preference_result = sidecar.ok(preference.clone());
    let retained = preview_commit(&mut sidecar, 1, "738417289+1", "retained");
    let retained_result = sidecar.ok(retained.clone());
    let deleted = preview_commit(&mut sidecar, 2, "754837281+1", "deleted");
    let deleted_result = sidecar.ok(deleted.clone());
    let private = preview_commit(&mut sidecar, 3, "584321786+1", "private");
    let mut private_result = sidecar.ok(private.clone());
    let private_id = private_result
        .as_object_mut()
        .unwrap()
        .remove("historyId")
        .unwrap();
    sidecar.ok(json!({"op":"shutdown"}));
    assert!(sidecar.child.wait().unwrap().success());

    let path = state.0.join("remya/launcher/calculator.sqlite3");
    let db = rusqlite::Connection::open(&path).unwrap();
    db.execute_batch(
        "ALTER TABLE receipts DROP COLUMN history_id;
        PRAGMA user_version=1; PRAGMA journal_mode=WAL; PRAGMA secure_delete=OFF;",
    )
    .unwrap();
    for (token, result) in [
        ("retained", &retained_result),
        ("deleted", &deleted_result),
        ("private", &private_result),
    ] {
        db.execute(
            "UPDATE receipts SET result=?1 WHERE token=?2",
            [result.to_string(), token.to_owned()],
        )
        .unwrap();
    }
    for id in [&deleted_result["historyId"], &private_id] {
        db.execute("DELETE FROM history WHERE id=?1", [id.as_str().unwrap()])
            .unwrap();
    }
    drop(db);

    let mut reopened = Sidecar::spawn(&state.0);
    reopened.ok(json!({"op":"hello"}));
    assert_eq!(reopened.ok(retained), retained_result);
    assert_eq!(reopened.ok(preference), preference_result);
    for request in [deleted, private] {
        assert_eq!(
            reopened.call(request)["error"]["code"],
            "commit_result_unavailable"
        );
    }
    let db = rusqlite::Connection::open(&path).unwrap();
    let copies: u32 = db
        .query_row(
        "SELECT count(*) FROM receipts WHERE token IN ('retained','deleted','private') AND result != ''",
            [],
            |row| row.get(0),
        )
        .unwrap();
    assert_eq!(copies, 0);
    assert_database_excludes(&path, &[b"754837282", b"584321787"]);
}

#[test]
fn future_or_corrupt_storage_preserves_data_and_math() {
    for future_version in [false, true] {
        let state = State::new();
        let directory = state.0.join("remya/launcher");
        fs::create_dir_all(&directory).unwrap();
        let path = directory.join("calculator.sqlite3");
        if future_version {
            let db = rusqlite::Connection::open(&path).unwrap();
            db.execute_batch("CREATE TABLE future_data(value TEXT); INSERT INTO future_data VALUES ('keep'); PRAGMA user_version=3;").unwrap();
        } else {
            fs::write(&path, b"invalid SQLite file").unwrap();
        }
        use std::os::unix::fs::PermissionsExt;
        fs::set_permissions(&directory, fs::Permissions::from_mode(0o700)).unwrap();
        fs::set_permissions(&path, fs::Permissions::from_mode(0o600)).unwrap();
        let original = fs::read(&path).unwrap();

        let mut sidecar = Sidecar::spawn(&state.0);
        sidecar.ok(json!({"op":"hello"}));
        assert_eq!(sidecar.ok(json!({"op":"status"}))["status"], "degraded");
        assert_eq!(
            sidecar.ok(preview(1, "2+2"))["candidates"][0]["value"]["decimal"],
            "4"
        );
        assert_eq!(
            sidecar.call(json!({"op":"historyList"}))["error"]["code"],
            "storage_unavailable"
        );
        sidecar.ok(json!({"op":"shutdown"}));
        assert!(sidecar.child.wait().unwrap().success());
        assert_eq!(fs::read(&path).unwrap(), original);
    }
}
