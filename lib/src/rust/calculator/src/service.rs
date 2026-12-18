use std::sync::atomic::AtomicU64;

use jiff::Timestamp;
use jiff::tz::TimeZone;
use rusqlite::params;
use serde_json::{Value, json};

use crate::math::{self, Budget};
use crate::programmer::ProgrammerSettings;
use crate::protocol::{Candidate, Diagnostic, FRAME_LIMIT, Mode, Operation, Scope, VERSION};
use crate::storage::{self, Store, unavailable};
use crate::{date, discovery, float, fx, programmer, time, units};

mod transport;

pub use transport::serve;

struct Request {
    id: String,
    operation: Operation,
    fingerprint: String,
}

#[derive(Default)]
struct Session {
    preview: Option<Preview>,
    store: Option<Store>,
    opened_store: bool,
}

struct Preview {
    raw: String,
    revision: u64,
    mode: Mode,
    candidates: Vec<Candidate>,
    ambiguous: bool,
}

impl Session {
    fn store(&mut self) -> Result<&mut Store, Diagnostic> {
        if !self.opened_store {
            self.opened_store = true;
            self.store = Store::open().ok();
        }
        self.store
            .as_mut()
            .ok_or_else(|| Diagnostic::error("storage_unavailable"))
    }

    fn handle(&mut self, request: Request, latest: &AtomicU64) -> Result<Value, Diagnostic> {
        let budget = Budget::new(request.operation.revision().unwrap_or(u64::MAX), latest);
        let fingerprint = request.fingerprint.as_str();
        match request.operation {
            Operation::Hello {} => Ok(json!({
                "protocolVersion":VERSION,"engine":"remya-calculator","engineVersion":env!("CARGO_PKG_VERSION"),
                "capabilities":["math","units","bases","catalog","completion","float","time","date","fx","history","variables","preferences"]
            })),
            Operation::Status {} => {
                let db = self.store().ok().map(|store| store.connection());
                let status = if db.is_some() { "ready" } else { "degraded" };
                let fx = if db.is_some_and(|db| {
                    db.query_row("SELECT 1 FROM fx_snapshots LIMIT 1", [], |_| Ok(()))
                        .is_ok()
                }) {
                    "cached"
                } else {
                    "rate_unavailable"
                };
                Ok(
                    json!({"status":status,"fx":fx,"programmer":get_pref(db, "programmer").unwrap_or_else(|| json!(ProgrammerSettings::default()))}),
                )
            }
            Operation::Shutdown {} | Operation::Cancel { .. } => Ok(json!({})),
            Operation::Preview {
                query,
                revision,
                scope,
                mode,
                settings,
                cursor_utf16,
            } => self.preview(
                query,
                revision,
                scope,
                mode,
                settings,
                cursor_utf16,
                &budget,
            ),
            Operation::CatalogSearch { query, limit, .. } => {
                math::normalize(&query, 4096)?;
                budget.check()?;
                Ok(json!({"entries":discovery::search(&query, limit.min(16))}))
            }
            Operation::Complete {
                query,
                cursor_utf16,
                ..
            } => {
                math::normalize(&query, 4096)?;
                budget.check()?;
                Ok(json!({"completions":discovery::complete(&query, cursor_utf16)}))
            }
            Operation::HistoryList { limit, before } => self
                .store()?
                .history(limit.unwrap_or(20).clamp(1, 50), before),
            Operation::VariablesList {} => {
                let entries: Vec<_> = storage::definitions(self.store()?.connection())?
                    .into_iter()
                    .map(|(name, expression)| json!({"name":name,"expression":expression}))
                    .collect();
                let mut size = 0;
                let entries: Vec<_> = entries
                    .into_iter()
                    .take_while(|entry| {
                        size += entry.to_string().len();
                        size < FRAME_LIMIT - 1024
                    })
                    .collect();
                Ok(json!({"entries":entries}))
            }
            Operation::Commit {
                candidate_id,
                revision,
                idempotency_key,
                format_id,
                remember_choice,
            } => self.commit(
                &candidate_id,
                revision,
                &idempotency_key,
                format_id.as_deref(),
                remember_choice,
                fingerprint,
                &budget,
            ),
            Operation::HistoryDelete {
                history_id,
                idempotency_key,
            } => {
                let id = history_id
                    .parse::<i64>()
                    .map_err(|_| Diagnostic::error("invalid_request"))?;
                self.store()?
                    .remove_history(&idempotency_key, fingerprint, |tx| {
                        let changed = tx
                            .execute("DELETE FROM history WHERE id=?1", [id])
                            .map_err(unavailable)?;
                        Ok(json!({"deleted":changed}))
                    })
            }
            Operation::HistoryPin {
                history_id,
                pinned,
                idempotency_key,
            } => {
                let id = history_id
                    .parse::<i64>()
                    .map_err(|_| Diagnostic::error("invalid_request"))?;
                self.store()?.mutate(&idempotency_key, fingerprint, |tx| {
                    let changed = tx
                        .execute(
                            "UPDATE history SET pinned=?1 WHERE id=?2",
                            params![pinned, id],
                        )
                        .map_err(unavailable)?;
                    Ok(json!({"updated":changed}))
                })
            }
            Operation::HistoryClear {
                include_pinned,
                idempotency_key,
            } => self
                .store()?
                .remove_history(&idempotency_key, fingerprint, |tx| {
                    let changed = tx
                        .execute("DELETE FROM history WHERE ?1 OR pinned=0", [include_pinned])
                        .map_err(unavailable)?;
                    Ok(json!({"deleted":changed}))
                }),
            Operation::SaveVariable {
                name,
                expression,
                idempotency_key,
            } => {
                storage::variable_name(&name, true)?;
                let expression = math::normalize(&expression, 512)?.trim().to_owned();
                self.store()?.mutate(&idempotency_key, fingerprint, |tx| {
                    let mut definitions = storage::definitions(tx)?;
                    definitions.insert(name.clone(), expression.clone());
                    if definitions.len() > 128 {
                        return Err(Diagnostic::error("resource_limit"));
                    }
                    storage::context(&definitions, &budget)?;
                    tx.execute(
                        "INSERT INTO variables(name,expression) VALUES(?1,?2) ON CONFLICT(name) DO UPDATE SET expression=excluded.expression",
                        params![name,expression],
                    ).map_err(unavailable)?;
                    Ok(json!({"variableId":name}))
                })
            }
            Operation::VariableDelete {
                name,
                idempotency_key,
            } => {
                storage::variable_name(&name, false)?;
                self.store()?.mutate(&idempotency_key, fingerprint, |tx| {
                    let changed = tx
                        .execute("DELETE FROM variables WHERE name=?1", [&name])
                        .map_err(unavailable)?;
                    let definitions = storage::definitions(tx)?;
                    storage::context(&definitions, &budget)?;
                    Ok(json!({"deleted":changed}))
                })
            }
            Operation::PreferencesSet {
                key,
                value,
                idempotency_key,
            } => {
                validate_preference(&key, &value)?;
                self.store()?.mutate(&idempotency_key, fingerprint, |tx| {
                    tx.execute(
                        "INSERT INTO preferences(key,value) VALUES(?1,?2) ON CONFLICT(key) DO UPDATE SET value=excluded.value",
                        params![key,value.to_string()],
                    ).map_err(unavailable)?;
                    Ok(json!({"key":key,"value":value}))
                })
            }
            Operation::FxRefresh { .. } => unreachable!("refresh runs on the network worker"),
        }
    }

    #[allow(clippy::too_many_arguments)]
    fn preview(
        &mut self,
        raw: String,
        revision: u64,
        scope: Scope,
        mode: Mode,
        settings: Option<ProgrammerSettings>,
        cursor_utf16: Option<usize>,
        budget: &Budget<'_>,
    ) -> Result<Value, Diagnostic> {
        budget.check()?;
        self.preview = None;
        let map_error = |error: Diagnostic| {
            if !matches!(mode, Mode::Auto | Mode::Math)
                && matches!(error.code.as_str(), "invalid_syntax" | "unknown_identifier")
            {
                type_mismatch(mode)
            } else {
                error
            }
        };
        let shadow = math::normalize(
            &raw,
            if matches!(scope, Scope::All) {
                512
            } else {
                4096
            },
        )
        .map_err(map_error)?;
        let query = shadow.trim();
        if query.is_empty() || (matches!(scope, Scope::All) && !math::admits_all(query)) {
            return Ok(json!({"status":"empty","candidates":[],"completions":[],"diagnostics":[]}));
        }
        let calc = matches!(scope, Scope::Calc);
        let discover = matches!(mode, Mode::Auto | Mode::Math | Mode::Units);
        let mut diagnostics = Vec::new();
        let mut completions = Vec::new();
        let mut catalog = Vec::new();
        let cursor = cursor_utf16.unwrap_or_else(|| raw.encode_utf16().count());
        if calc && discover && query.split_whitespace().count() > 1 {
            if query
                .chars()
                .all(|c| c.is_alphabetic() || c.is_whitespace() || c == '-')
                && !matches!(
                    query.split_whitespace().next(),
                    Some("sqrt" | "sin" | "cos" | "tan" | "log" | "ln" | "abs" | "roll")
                )
            {
                let entries = discovery::search(query, 6);
                if entries.first().is_some_and(|entry| {
                    matches!(entry["scoreTier"].as_str(), Some("exact" | "exact_alias"))
                }) {
                    return Ok(
                        json!({"status":"catalog","candidates":[],"completions":[],"diagnostics":[],"catalogEntries":entries}),
                    );
                }
            }
            if let Some((quantity, token)) = query.rsplit_once(char::is_whitespace)
                && quantity.trim().parse::<f64>().is_ok()
                && token.chars().all(char::is_alphabetic)
            {
                let options: Vec<_> = discovery::complete(&raw, cursor)
                    .into_iter()
                    .filter(|entry| {
                        entry["kind"] == "unit"
                            && matches!(entry["scoreTier"].as_str(), Some("prefix" | "exact_alias"))
                    })
                    .collect();
                if options.len() > 1
                    && !options
                        .iter()
                        .any(|entry| entry["canonicalSymbol"] == token)
                {
                    return Ok(
                        json!({"status":"completion","candidates":[],"completions":options,"diagnostics":[]}),
                    );
                }
            }
        }
        let db = self.store().ok().map(|store| store.connection());
        let now = Timestamp::now();
        let pinned = get_pref(db, "pinnedZones")
            .and_then(|v| serde_json::from_value::<Vec<String>>(v).ok())
            .unwrap_or_else(|| {
                ["Asia/Tokyo", "Europe/London", "UTC"]
                    .into_iter()
                    .map(str::to_owned)
                    .collect()
            });
        let preferred =
            get_pref(db, "preferredCurrency").and_then(|v| v.as_str().map(str::to_owned));
        let snapshot: Option<fx::Snapshot> = db
            .and_then(|db| {
                db.query_row(
                    "SELECT snapshot FROM fx_snapshots ORDER BY rowid DESC LIMIT 1",
                    [],
                    |row| row.get::<_, String>(0),
                )
                .ok()
            })
            .and_then(|s| serde_json::from_str(&s).ok())
            .filter(|snapshot: &fx::Snapshot| snapshot.freshness(now) != fx::Freshness::Invalid);
        let settings = settings
            .or_else(|| get_pref(db, "programmer").and_then(|v| serde_json::from_value(v).ok()))
            .unwrap_or_default();
        if !matches!(settings.bit_width, 8 | 16 | 32 | 64 | 128) {
            return Err(Diagnostic::error("invalid_request"));
        }
        let mut math = || {
            let context = match db
                .map(storage::definitions)
                .transpose()
                .and_then(|definitions| storage::context(&definitions.unwrap_or_default(), budget))
            {
                Ok(context) => context,
                Err(error) => {
                    diagnostics.push(error);
                    fend_core::Context::new()
                }
            };
            math::preview(query, &context, budget)
        };
        let time = || time::preview(query, now, &pinned);
        let date = || {
            date::preview(
                &shadow,
                &now.to_zoned(TimeZone::system()),
                mode == Mode::Date,
            )
        };
        let fx = || fx::preview(query, now, snapshot.as_ref(), preferred.as_deref());
        let units = || units::preview(&shadow, &raw);
        let result = match mode {
            Mode::Auto => Some(
                float::preview(query)
                    .or_else(time)
                    .or_else(|| {
                        let reading = date()?;
                        Some(match reading.certainty {
                            date::Certainty::Certain => reading.result.map(|value| vec![value]),
                            certainty => match (reading.result, math()) {
                                (Ok(date), Ok(math)) => {
                                    Ok(if matches!(certainty, date::Certainty::Likely) {
                                        vec![date, math]
                                    } else {
                                        vec![math, date]
                                    })
                                }
                                (Ok(value), Err(_)) | (Err(_), Ok(value)) => Ok(vec![value]),
                                (Err(_), Err(error)) => Err(error),
                            },
                        })
                    })
                    .or_else(fx)
                    .or_else(units)
                    .or_else(|| programmer::preview(query, settings, false))
                    .unwrap_or_else(|| math().map(|value| vec![value])),
            ),
            Mode::Math => Some(math().map(|value| vec![value])),
            Mode::Units => units(),
            Mode::Currency => fx(),
            Mode::Date => {
                time().or_else(|| date().map(|reading| reading.result.map(|value| vec![value])))
            }
            Mode::Bits => float::preview(query)
                .or_else(|| float::preview_decimal(query))
                .or_else(|| programmer::preview(query, settings, true)),
        }
        .unwrap_or_else(|| Err(type_mismatch(mode)));
        budget.check()?;
        let (mut candidates, mut status) = match result {
            Ok(mut values) => {
                values.truncate(16);
                let needs_choice = values.len() > 1;
                (
                    values,
                    if needs_choice {
                        "needs_disambiguation"
                    } else {
                        "ready"
                    },
                )
            }
            Err(error) if !calc => {
                // The launcher can fetch missing or expired rates and ask again.
                if matches!(error.code.as_str(), "rate_stale" | "rate_unavailable") {
                    diagnostics.push(error);
                }
                (vec![], "empty")
            }
            Err(error) => {
                if discover
                    && matches!(
                        error.code.as_str(),
                        "unknown_identifier" | "invalid_syntax" | "incomplete_input"
                    )
                {
                    completions = discovery::complete(&raw, cursor);
                    if query.starts_with(char::is_alphabetic)
                        && query
                            .chars()
                            .all(|c| c.is_alphabetic() || c.is_whitespace() || c == '-')
                    {
                        catalog = discovery::search(query, 6);
                    }
                }
                let status = if !completions.is_empty() {
                    "completion"
                } else if !catalog.is_empty() {
                    "catalog"
                } else if error.code == "incomplete_input" {
                    "incomplete"
                } else {
                    "invalid"
                };
                if matches!(status, "invalid" | "incomplete") {
                    diagnostics.push(map_error(error));
                }
                (vec![], status)
            }
        };
        let alias = alias_key(&raw, &candidates);
        if let Some((alias, db)) = alias.as_ref().zip(db) {
            let preference: Option<String> = db
                .query_row(
                    "SELECT candidate FROM alias_choices WHERE alias=?1",
                    [alias],
                    |r| r.get(0),
                )
                .ok();
            if let Some(index) = candidates
                .iter()
                .position(|candidate| Some(&candidate.id) == preference.as_ref())
            {
                candidates[..=index].rotate_right(1);
            }
        }
        if candidates.is_empty() && status == "ready" {
            status = "empty";
        }
        for candidate in &mut candidates {
            candidate.formats.truncate(16);
            candidate.diagnostics.truncate(8);
        }
        let primary = candidates
            .first()
            .and_then(|candidate| (!candidate.formats.is_empty()).then_some(candidate.id.as_str()));
        let data = json!({
            "status":status,"primaryCandidateId":primary,"diagnostics":diagnostics,"candidates":candidates,
            "completions":completions,"catalogEntries":catalog,"actions":actions(&candidates, &diagnostics),
        });
        self.preview = Some(Preview {
            raw,
            revision,
            mode,
            ambiguous: candidates.len() > 1,
            candidates,
        });
        Ok(data)
    }

    #[allow(clippy::too_many_arguments)]
    fn commit(
        &mut self,
        candidate_id: &str,
        revision: u64,
        token: &str,
        format_id: Option<&str>,
        remember_choice: bool,
        fingerprint: &str,
        budget: &Budget<'_>,
    ) -> Result<Value, Diagnostic> {
        if let Some(value) = self.store()?.receipt(token, fingerprint)? {
            return Ok(value);
        }
        let stale = || Diagnostic::error("stale_revision");
        budget.check().map_err(|_| stale())?;
        let preview = self
            .preview
            .as_ref()
            .filter(|p| p.revision == revision)
            .ok_or_else(stale)?;
        let candidate = preview
            .candidates
            .iter()
            .find(|candidate| candidate.id == candidate_id)
            .ok_or_else(|| Diagnostic::error("invalid_candidate"))?;
        let format = match format_id {
            Some(id) => candidate.formats.iter().find(|format| format.id == id),
            None => candidate.formats.first(),
        }
        .ok_or_else(|| Diagnostic::error("invalid_format"))?;
        let alias = if remember_choice && preview.ambiguous {
            alias_key(&preview.raw, &preview.candidates)
        } else {
            None
        };
        let query = if preview.mode == Mode::Auto {
            preview.raw.clone()
        } else {
            format!("{}:{}", preview.mode.name(), preview.raw)
        };
        let payload = serde_json::to_string(candidate).map_err(unavailable)?;
        if payload.len() > 12000 {
            return Err(Diagnostic::error("resource_limit"));
        }
        let format_id = format.id.clone();
        let result =
            json!({"candidate":candidate,"formatId":format_id,"copyText":format.copy_text});
        let now = Timestamp::now();
        self.store()?.commit(token, fingerprint, |tx| {
            budget.check().map_err(|_| stale())?;
            let history_enabled = pref(tx, "historyEnabled").and_then(|v| v.as_bool()).unwrap_or(true);
            let mut result = result;
            let history_id = if history_enabled {
                tx.execute("INSERT INTO history(committed_at,query,candidate,format) VALUES(?1,?2,?3,?4)",
                    params![now.to_string(), query, payload, format_id]).map_err(unavailable)?;
                let id = tx.last_insert_rowid();
                result["historyId"] = json!(id.to_string());
                let retention = pref(tx, "retentionDays").and_then(|v| v.as_u64()).unwrap_or(30);
                let cutoff = now.checked_sub(jiff::SignedDuration::from_hours(retention as i64 * 24)).map_err(unavailable)?;
                tx.execute(
                    "DELETE FROM history WHERE pinned=0 AND (julianday(committed_at)<julianday(?1)
                    OR id NOT IN (SELECT id FROM history WHERE pinned=0 ORDER BY id DESC LIMIT 1000))",
                    [cutoff.to_string()],
                ).map_err(unavailable)?;
                Some(id)
            } else {
                None
            };
            if let Some(alias) = alias {
                tx.execute(
                    "INSERT INTO alias_choices(alias,candidate,usages) VALUES(?1,?2,1) ON CONFLICT(alias)
                    DO UPDATE SET candidate=excluded.candidate, usages=min(100,alias_choices.usages+1)",
                    params![alias,candidate_id],
                ).map_err(unavailable)?;
                tx.execute("DELETE FROM alias_choices WHERE rowid NOT IN (SELECT rowid FROM alias_choices ORDER BY usages DESC, rowid DESC LIMIT 256)", []).map_err(unavailable)?;
            }
            Ok((result, history_id))
        })
    }
}

fn refresh(session: &mut Session, token: &str, fingerprint: &str) -> Result<Value, Diagnostic> {
    let store = session.store()?;
    if let Some(result) = store.receipt(token, fingerprint)? {
        return Ok(result);
    }
    let now = Timestamp::now();
    let snapshot = fx::refresh(now)?;
    snapshot.validate(now)?;
    let serialized = serde_json::to_string(&snapshot).map_err(unavailable)?;
    let id = format!("{}-{}", snapshot.id, snapshot.fetched_at_utc);
    store.mutate(token, fingerprint, |tx| {
            tx.execute("INSERT OR IGNORE INTO fx_snapshots(id,snapshot) VALUES(?1,?2)", params![id,serialized]).map_err(unavailable)?;
            tx.execute("DELETE FROM fx_snapshots WHERE rowid NOT IN (SELECT rowid FROM fx_snapshots ORDER BY rowid DESC LIMIT 16)", []).map_err(unavailable)?;
            Ok(json!({"snapshotId":id,"status":"ready"}))
        })
}

fn alias_key(raw: &str, candidates: &[Candidate]) -> Option<String> {
    if let [first, second] = candidates
        && matches!(
            (first.kind.as_str(), second.kind.as_str()),
            ("date", "math") | ("math", "date")
        )
    {
        let shadow = math::normalize(raw, 4096).ok()?;
        let style = if date::starts_with_iso_date(&shadow) {
            "iso"
        } else {
            "loose"
        };
        let key: String = raw
            .chars()
            .filter(|c| !c.is_ascii_digit() && !c.is_whitespace())
            .collect();
        return (key.len() <= 128).then(|| format!("date_math:{style}:{key}"));
    }
    if candidates.len() < 2
        || !matches!(candidates[0].kind.as_str(), "unit_conversion" | "currency")
    {
        return None;
    }
    // Scope preferences to the exact written unit or currency pair, excluding its quantity.
    let key: String = raw
        .trim()
        .chars()
        .filter(|c| !c.is_ascii_digit() && *c != '.')
        .collect();
    (key.len() <= 128).then(|| format!("{}:{}", candidates[0].kind, key.trim()))
}

fn type_mismatch(mode: Mode) -> Diagnostic {
    let mut error = Diagnostic::error("type_mismatch");
    error.parameters = json!({"type":mode.name()});
    error
}

fn actions(candidates: &[Candidate], diagnostics: &[Diagnostic]) -> Vec<Value> {
    let mut actions = vec![json!({"id":"edit_query"}), json!({"id":"copy_expression"})];
    if candidates
        .iter()
        .any(|candidate| !candidate.formats.is_empty())
    {
        actions.push(json!({"id":"copy_selected_format"}));
    }
    if candidates
        .iter()
        .any(|candidate| candidate.kind == "currency")
        || diagnostics
            .iter()
            .any(|d| matches!(d.code.as_str(), "rate_unavailable" | "rate_stale"))
    {
        actions.push(json!({"id":"refresh_rates"}));
    }
    if candidates.len() > 1 {
        actions.push(json!({"id":"choose_candidate"}));
    }
    actions
}

fn pref(db: &rusqlite::Connection, key: &str) -> Option<Value> {
    let text: String = db
        .query_row("SELECT value FROM preferences WHERE key=?1", [key], |row| {
            row.get(0)
        })
        .ok()?;
    let value = serde_json::from_str(&text).ok()?;
    validate_preference(key, &value).ok()?;
    Some(value)
}

fn get_pref(db: Option<&rusqlite::Connection>, key: &str) -> Option<Value> {
    db.and_then(|db| pref(db, key))
}

fn validate_preference(key: &str, value: &Value) -> Result<(), Diagnostic> {
    let valid = match key {
        "historyEnabled" => value.is_boolean(),
        "retentionDays" => value.as_u64().is_some_and(|days| (1..=365).contains(&days)),
        "preferredCurrency" => {
            value.is_null()
                || matches!(
                    value.as_str(),
                    Some("CNY" | "JPY" | "USD" | "CAD" | "AUD" | "NZD" | "HKD" | "SGD")
                )
        }
        "programmer" => serde_json::from_value::<ProgrammerSettings>(value.clone())
            .is_ok_and(|settings| matches!(settings.bit_width, 8 | 16 | 32 | 64 | 128)),
        "pinnedZones" => value.as_array().is_some_and(|zones| {
            zones.len() <= 8
                && zones.iter().all(|zone| {
                    zone.as_str()
                        .is_some_and(|zone| zone.len() <= 64 && jiff::tz::db().get(zone).is_ok())
                })
        }),
        _ => false,
    };
    if !valid {
        return Err(Diagnostic::error("invalid_preference"));
    }
    Ok(())
}
