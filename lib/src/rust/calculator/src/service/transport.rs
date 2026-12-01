use std::collections::HashSet;
use std::io::{self, BufRead, BufReader, Read, Write};
use std::sync::Mutex;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::mpsc::{TrySendError, sync_channel};

use serde_json::{Value, json};
use sha2::{Digest, Sha256};

use super::{Request, Session, refresh};
use crate::protocol::{Diagnostic, FRAME_LIMIT, Operation, VERSION, response};

fn write_response(
    output: &Mutex<impl Write>,
    id: Option<&str>,
    revision: Option<u64>,
    result: Result<Value, Diagnostic>,
) -> io::Result<()> {
    let result = response(id, revision, result);
    let mut frame = serde_json::to_vec(&result)?;
    if frame.len() >= FRAME_LIMIT {
        frame = serde_json::to_vec(&response(
            id,
            revision,
            Err(Diagnostic::error("resource_limit")),
        ))?;
    }
    frame.push(b'\n');
    let mut output = output
        .lock()
        .map_err(|_| io::Error::other("calculator output unavailable"))?;
    output.write_all(&frame)?;
    output.flush()
}

fn read_frame(input: &mut impl BufRead, frame: &mut Vec<u8>) -> io::Result<Option<bool>> {
    frame.clear();
    let mut oversized = false;
    loop {
        let chunk = input.fill_buf()?;
        if chunk.is_empty() {
            return Ok((oversized || !frame.is_empty()).then_some(false));
        }
        let end = chunk.iter().position(|byte| *byte == b'\n');
        let count = end.map_or(chunk.len(), |index| index + 1);
        if !oversized && frame.len() + count <= FRAME_LIMIT {
            frame.extend_from_slice(&chunk[..count]);
        } else {
            oversized = true;
        }
        input.consume(count);
        if end.is_some() {
            return Ok(Some(!oversized));
        }
    }
}

pub fn serve(input: impl Read, output: impl Write + Send) -> io::Result<()> {
    let latest = AtomicU64::new(0);
    let output = Mutex::new(output);
    let mut input = BufReader::new(input);
    std::thread::scope(|scope| {
        let (sender, receiver) = sync_channel::<Request>(32);
        let output_ref = &output;
        let latest_ref = &latest;
        let worker = scope.spawn(move || {
            let mut session = Session::default();
            while let Ok(request) = receiver.recv() {
                let Request {
                    ref id,
                    ref operation,
                    ..
                } = request;
                let revision = operation.revision();
                let shutdown = matches!(operation, Operation::Shutdown {});
                let id = id.clone();
                write_response(
                    output_ref,
                    Some(&id),
                    revision,
                    session.handle(request, latest_ref),
                )?;
                if shutdown {
                    break;
                }
            }
            Ok::<_, io::Error>(())
        });
        let (refresh_sender, refresh_receiver) = sync_channel::<Request>(1);
        let network = scope.spawn(move || {
            let mut session = Session::default();
            while let Ok(request) = refresh_receiver.recv() {
                let Operation::FxRefresh { idempotency_key } = request.operation else {
                    unreachable!("network worker accepts only refresh");
                };
                let result = refresh(&mut session, &idempotency_key, &request.fingerprint);
                write_response(output_ref, Some(&request.id), None, result)?;
            }
            Ok::<_, io::Error>(())
        });
        let mut seen = HashSet::new();
        let mut frame = Vec::new();
        let read = (|| {
            let mut has_hello = false;
            let mut preview_revision = None;
            while let Some(valid) = read_frame(&mut input, &mut frame)? {
                if !valid {
                    write_response(&output, None, None, Err(Diagnostic::error("invalid_frame")))?;
                    continue;
                }
                let mut fields =
                    match serde_json::from_slice::<serde_json::Map<String, Value>>(&frame) {
                        Ok(fields) => fields,
                        Err(_) => {
                            write_response(
                                &output,
                                None,
                                None,
                                Err(Diagnostic::error("invalid_frame")),
                            )?;
                            continue;
                        }
                    };
                let id = fields
                    .remove("id")
                    .and_then(|value| value.as_str().map(str::to_owned))
                    .filter(|id| {
                        !id.is_empty()
                            && id.len() <= 64
                            && id
                                .bytes()
                                .all(|b| b.is_ascii_alphanumeric() || b"_-.".contains(&b))
                    });
                let version = fields.remove("v");
                let (Some(id), Some(version)) = (id, version) else {
                    write_response(
                        &output,
                        None,
                        None,
                        Err(Diagnostic::error("invalid_request")),
                    )?;
                    continue;
                };
                let revision = fields.get("revision").and_then(Value::as_u64);
                let error = |code| {
                    write_response(&output, Some(&id), revision, Err(Diagnostic::error(code)))
                };
                if version.as_u64() != Some(u64::from(VERSION)) {
                    error("unsupported_version")?;
                    continue;
                }
                if seen.len() >= 65_536 {
                    error("resource_limit")?;
                    break;
                }
                if !seen.insert(id.clone()) {
                    error("duplicate_id")?;
                    continue;
                }
                let fingerprint = format!(
                    "{:x}",
                    num_bigint::BigUint::from_bytes_be(&Sha256::digest(
                        Value::Object(fields.clone()).to_string()
                    ),)
                );
                let operation: Operation = match serde_json::from_value(Value::Object(fields)) {
                    Ok(operation) => operation,
                    Err(_) => {
                        error("invalid_request")?;
                        continue;
                    }
                };
                if !has_hello && !matches!(operation, Operation::Hello {} | Operation::Shutdown {})
                {
                    error("handshake_required")?;
                    continue;
                }
                has_hello = true;
                if let Operation::Preview { revision, .. } = operation {
                    if preview_revision.is_some_and(|previous| revision <= previous) {
                        error("stale_revision")?;
                        continue;
                    }
                    preview_revision = Some(revision);
                    latest.fetch_max(revision, Ordering::AcqRel);
                } else if let Operation::Cancel { revision } = operation {
                    latest.fetch_max(revision, Ordering::AcqRel);
                    write_response(&output, Some(&id), Some(revision), Ok(json!({})))?;
                    continue;
                }
                let shutdown = matches!(operation, Operation::Shutdown {});
                let request = Request {
                    id: id.clone(),
                    operation,
                    fingerprint,
                };
                if shutdown {
                    sender
                        .send(request)
                        .map_err(|_| io::Error::other("calculator worker stopped"))?;
                    break;
                }
                let queue = if matches!(request.operation, Operation::FxRefresh { .. }) {
                    &refresh_sender
                } else {
                    &sender
                };
                match queue.try_send(request) {
                    Ok(()) => {}
                    Err(TrySendError::Full(_)) => error("resource_limit")?,
                    Err(TrySendError::Disconnected(_)) => break,
                }
            }
            Ok::<_, io::Error>(())
        })();
        drop(sender);
        drop(refresh_sender);
        let network_result = network
            .join()
            .map_err(|_| io::Error::other("calculator network worker stopped"))?;
        let result = worker
            .join()
            .map_err(|_| io::Error::other("calculator worker stopped"))?;
        read.and(result).and(network_result)
    })
}
