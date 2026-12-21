use serde_json::Value;
use std::{env, fs, process};

const DEFAULT_LIMIT_MINUTES: f64 = 30.0;

fn fail(message: impl AsRef<str>) -> ! {
    eprintln!("time-limit: {}", message.as_ref());
    process::exit(2);
}

fn main() {
    let mut args = env::args().skip(1);
    let input_path = args
        .next()
        .unwrap_or_else(|| fail("usage: time-limit INPUT_JSON OUTPUT_JSON [LIMIT_MINUTES]"));
    let output_path = args
        .next()
        .unwrap_or_else(|| fail("usage: time-limit INPUT_JSON OUTPUT_JSON [LIMIT_MINUTES]"));
    let limit = match args.next() {
        Some(value) => value
            .parse::<f64>()
            .unwrap_or_else(|_| fail("LIMIT_MINUTES must be a number")),
        None => DEFAULT_LIMIT_MINUTES,
    };
    if args.next().is_some() {
        fail("usage: time-limit INPUT_JSON OUTPUT_JSON [LIMIT_MINUTES]");
    }
    if !limit.is_finite() || limit < 0.0 {
        fail("LIMIT_MINUTES must be a finite, non-negative number");
    }

    let input = fs::read_to_string(&input_path)
        .unwrap_or_else(|error| fail(format!("cannot read {input_path}: {error}")));
    let value: Value = serde_json::from_str(&input)
        .unwrap_or_else(|error| fail(format!("cannot parse {input_path}: {error}")));
    let records = value
        .as_array()
        .unwrap_or_else(|| fail("input JSON must be an array of records"));

    let mut kept = Vec::with_capacity(records.len());
    for (index, record) in records.iter().enumerate() {
        let object = record
            .as_object()
            .unwrap_or_else(|| fail(format!("record {index} must be a JSON object")));
        let time = object
            .get("time")
            .and_then(Value::as_f64)
            .unwrap_or_else(|| fail(format!("record {index} must have numeric field 'time'")));
        if !time.is_finite() {
            fail(format!("record {index} has a non-finite 'time'"));
        }
        if time < limit {
            kept.push(record.clone());
        }
    }

    let output = serde_json::to_string_pretty(&Value::Array(kept))
        .unwrap_or_else(|error| fail(format!("cannot encode output JSON: {error}")));
    fs::write(&output_path, format!("{output}\n"))
        .unwrap_or_else(|error| fail(format!("cannot write {output_path}: {error}")));
}
