//! What ng-name and ng-word share: the reference list, and saying what was removed and why.

use serde_json::Value;
use std::{env, fs, process};

/// An entry of the list, with the reason written beside it.
#[derive(Debug, PartialEq)]
pub struct Rule {
    pub wanted: String,
    pub reason: Option<String>,
}

/// The list: an array of {"match": ..., "reason": ...}, the reason being optional. An entry of another
/// shape is an error, for skipping it would let through what the user meant to remove.
pub fn rules(list: &str) -> Result<Vec<Rule>, String> {
    let entries: Vec<Value> = serde_json::from_str(list).map_err(|_| "not a JSON array")?;
    let rule = |(n, entry): (usize, &Value)| match entry["match"].as_str().map(str::trim) {
        Some(wanted) if !wanted.is_empty() => {
            Ok(Rule { wanted: wanted.into(), reason: entry["reason"].as_str().map(String::from) })
        }
        _ => Err(format!("entry {} has no \"match\"", n + 1)),
    };
    entries.iter().enumerate().map(rule).collect()
}

/// For comparing: case and the kind and number of spaces do not matter.
pub fn folded(text: &str) -> String {
    text.split_whitespace().collect::<Vec<_>>().join(" ").to_lowercase()
}

fn field<'a>(record: &'a Value, key: &str) -> &'a str {
    record[key].as_str().unwrap_or("")
}

/// The author's id as it is, or the whole name shown.
pub fn is_by(record: &Value, wanted: &str) -> bool {
    field(record, "author_id") == wanted || folded(field(record, "author")) == folded(wanted)
}

/// Anywhere in the text or the description.
pub fn says(record: &Value, wanted: &str) -> bool {
    ["text", "description"].iter().any(|key| folded(field(record, key)).contains(&folded(wanted)))
}

fn plain(text: &str) -> String {
    text.chars().map(|c| if c.is_control() { ' ' } else { c }).collect()
}

pub fn run(name: &str, matches: fn(&Value, &str) -> bool) {
    let fail = |message: String| -> ! {
        eprintln!("{name}: {message}");
        process::exit(2);
    };
    let args: Vec<String> = env::args().skip(1).collect();
    let [input, output, list] = args.as_slice() else {
        fail(format!("usage: {name} INPUT_JSON OUTPUT_JSON LIST_JSON"));
    };
    let read = |path: &String| fs::read_to_string(path).unwrap_or_else(|e| fail(format!("cannot read {path}: {e}")));
    let rules = rules(&read(list)).unwrap_or_else(|e| fail(format!("{list}: {e}")));
    let records = match serde_json::from_str(&read(input)) {
        Ok(Value::Array(records)) if records.iter().all(Value::is_object) => records,
        _ => fail(format!("{input} is not a JSON array of records")),
    };
    let all = records.len();
    let kept: Vec<Value> = records
        .into_iter()
        .filter(|record| match rules.iter().find(|rule| matches(record, &rule.wanted)) {
            None => true,
            Some(rule) => {
                let why = rule.reason.as_ref().map(|r| format!(" ({r})")).unwrap_or_default();
                let (text, author) = (field(record, "text"), field(record, "author"));
                eprintln!("{}", plain(&format!("{name}: removed by {}{why}: {text} [{author}]", rule.wanted)));
                false
            }
        })
        .collect();
    let json = serde_json::to_string_pretty(&kept).expect("records are JSON");
    fs::write(output, json + "\n").unwrap_or_else(|e| fail(format!("cannot write {output}: {e}")));
    eprintln!("{name}: kept {} of {all}, by {} entries", kept.len(), rules.len());
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn an_entry_is_a_match_and_its_reason() {
        let list = r#"[{"match": " 切り抜き ", "reason": "本家だけ"}, {"match": "b", "other": 1}]"#;
        let rule = |wanted: &str, reason: Option<&str>| Rule { wanted: wanted.into(), reason: reason.map(Into::into) };
        assert_eq!(rules(list), Ok(vec![rule("切り抜き", Some("本家だけ")), rule("b", None)]));
        assert_eq!(rules("[]"), Ok(vec![]));
        for bad in ["", "{}", r#"["a"]"#, r#"[{"match": ""}]"#, r#"[{"reason": "a"}]"#] {
            assert!(rules(bad).is_err(), "{bad}");
        }
    }

    #[test]
    fn a_name_is_whole_and_a_word_is_anywhere() {
        let record = json!({"author": "Alice  Cat", "author_id": "UCa", "text": "猫 Shorts", "description": null});
        assert!(is_by(&record, "alice cat") && is_by(&record, "UCa"));
        assert!(!is_by(&record, "Alice") && !is_by(&record, "uca") && !is_by(&json!({}), "x"));
        assert!(says(&record, "shorts") && says(&record, "猫"));
        assert!(!says(&record, "Alice") && !says(&json!({}), "x"));
    }
}
