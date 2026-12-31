//! Removes the records of videos as long as a limit or longer, by `duration_text`. A record whose length
//! is not known (a live stream, another site) is kept, and counted on stderr.

use serde_json::Value;
use std::{env, fs, process};

const DEFAULT_LIMIT_MINUTES: f64 = 30.0;

fn fail(message: impl AsRef<str>) -> ! {
    eprintln!("time-limit: {}", message.as_ref());
    process::exit(2);
}

/// The seconds of a length as YouTube writes it: M:SS or H:MM:SS.
fn seconds(text: &str) -> Option<u64> {
    let parts: Vec<&str> = text.split(':').collect();
    if !(2..=3).contains(&parts.len()) {
        return None;
    }
    parts.iter().try_fold(0u64, |total, part| {
        if !part.bytes().all(|b| b.is_ascii_digit()) {
            return None;
        }
        total.checked_mul(60)?.checked_add(part.parse().ok()?)
    })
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
    let mut unknown = 0;
    for (index, record) in records.iter().enumerate() {
        if !record.is_object() {
            fail(format!("record {index} must be a JSON object"));
        }
        match record["duration_text"].as_str().and_then(seconds) {
            Some(length) if length as f64 >= limit * 60.0 => continue,
            Some(_) => {}
            None => unknown += 1,
        }
        kept.push(record.clone());
    }
    eprintln!(
        "time-limit: kept {} of {}, {unknown} of them without a length",
        kept.len(),
        records.len()
    );

    let output = serde_json::to_string_pretty(&Value::Array(kept))
        .unwrap_or_else(|error| fail(format!("cannot encode output JSON: {error}")));
    fs::write(&output_path, format!("{output}\n"))
        .unwrap_or_else(|error| fail(format!("cannot write {output_path}: {error}")));
}

#[cfg(test)]
mod tests {
    use super::seconds;

    #[test]
    fn a_length_is_read_and_anything_else_is_unknown() {
        assert_eq!(seconds("0:07"), Some(7));
        assert_eq!(seconds("12:34"), Some(754));
        assert_eq!(seconds("1:02:03"), Some(3723));
        for other in ["", "7", "LIVE", "1:2:3:4", "1:-2", "1:+2", "1:", "99999999999999999999:00", "9999999999999999999:00"] {
            assert_eq!(seconds(other), None, "{other}");
        }
    }
}
