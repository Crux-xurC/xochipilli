//! A list of xochipilli.index.v1 records in the terminal, with a picture of the one under the cursor.
//! Enter plays it where the site's settings have `play`, and opens it in the browser elsewhere.
//!
//! fzf is the list, chafa draws, curl gets a picture when its record is looked at, mpv plays. fzf runs
//! this program again for the preview and the keys.

use serde_json::Value;
use std::{
    env, fs,
    io::{self, BufRead, Write},
    os::unix::{fs::DirBuilderExt, process::CommandExt},
    path::{Path, PathBuf},
    process::{self, Command, Stdio},
    thread::sleep,
    time::{Duration, Instant},
};

type Result<T> = std::result::Result<T, String>;

const SELF: &str = "XOCHIPILLI_VIEW";
const DIR: &str = "XOCHIPILLI_VIEW_DIR";
const PICTURE_MAX_BYTES: &str = "10000000";

/// Text of a page, made safe for a terminal and for one line.
fn plain(text: &str) -> String {
    let clean: String = text.chars().map(|c| if c.is_control() { ' ' } else { c }).collect();
    clean.split_whitespace().collect::<Vec<_>>().join(" ")
}

fn field(record: &Value, key: &str) -> String {
    plain(record[key].as_str().unwrap_or(""))
}

fn title(record: &Value) -> String {
    ["text", "url"].iter().map(|key| field(record, key)).find(|s| !s.is_empty()).unwrap_or_default()
}

fn row(record: &Value) -> String {
    let more: Vec<String> =
        ["duration_text", "author"].iter().map(|key| field(record, key)).filter(|s| !s.is_empty()).collect();
    if more.is_empty() { title(record) } else { format!("{}  [{}]", title(record), more.join(" / ")) }
}

/// The host of an http(s) address; none for anything else.
fn host(address: &str) -> Option<String> {
    let rest = address.strip_prefix("https://").or_else(|| address.strip_prefix("http://"))?;
    if address.chars().any(|c| c.is_control() || c.is_whitespace() || c == '\\') {
        return None;
    }
    let authority = rest.split(['/', '?', '#']).next()?;
    // A name before an @ could pass for the host.
    if authority.contains('@') {
        return None;
    }
    let host = authority.split(':').next()?;
    (!host.is_empty()).then(|| host.to_ascii_lowercase())
}

fn picture(record: &Value) -> Option<&str> {
    record["media"].as_array()?.iter().filter_map(|m| m["url"].as_str()).find(|url| host(url).is_some())
}

fn json(path: &Path) -> Result<Value> {
    let text = fs::read_to_string(path).map_err(|e| format!("cannot read {}: {e}", path.display()))?;
    serde_json::from_str(&text).map_err(|_| format!("not JSON: {}", path.display()))
}

fn base(variable: &str, default: &str) -> PathBuf {
    match env::var_os(variable) {
        Some(value) if !value.is_empty() => value.into(),
        _ => Path::new(&env::var_os("HOME").unwrap_or_default()).join(default),
    }
}

/// The mpv options of the site an address is of: Some when its items can be played. An address of no
/// known site is an error. The user's own file is laid over the shipped one, as in tools/lib/common.exs.
fn play(sites: &Path, own: &Path, address: &str) -> Result<Option<Vec<String>>> {
    let unknown = || format!("no known site has this address: {address:?}");
    let host = host(address).ok_or_else(unknown)?;
    let entries = fs::read_dir(sites).map_err(|e| format!("cannot read {}: {e}", sites.display()))?;
    for entry in entries.flatten() {
        let path = entry.path();
        if path.extension().is_none_or(|e| e != "json") {
            continue;
        }
        let shipped = json(&path)?;
        let own = own.join(entry.file_name());
        let own = if own.exists() { json(&own)? } else { Value::Null };
        let setting = |key: &str| own.get(key).unwrap_or(&shipped[key]).clone();
        if setting("hosts").as_array().is_some_and(|hosts| hosts.iter().any(|h| h == host.as_str())) {
            return Ok(setting("play")
                .as_array()
                .map(|options| options.iter().filter_map(|o| o.as_str().map(String::from)).collect()));
        }
    }
    Err(unknown())
}

fn start_error(program: &str, error: io::Error) -> String {
    match error.kind() {
        io::ErrorKind::NotFound => format!("{program} not found"),
        _ => format!("cannot start {program}: {error}"),
    }
}

fn open_in_browser(address: &str) -> Result<()> {
    let opener = env::var("XOCHIPILLI_OPENER").ok().filter(|s| !s.is_empty()).unwrap_or("xdg-open".into());
    // The browser outlives this program: none of its input or output, and not its Ctrl+C.
    let mut child = Command::new(&opener)
        .arg(address)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .process_group(0)
        .spawn()
        .map_err(|e| start_error(&opener, e))?;
    let start = Instant::now();
    while start.elapsed() < Duration::from_secs(2) {
        match child.try_wait() {
            Ok(Some(status)) if status.success() => return Ok(()),
            Ok(Some(status)) => return Err(format!("{opener}: {status}")),
            _ => sleep(Duration::from_millis(50)),
        }
    }
    Ok(())
}

fn play_with_mpv(options: &[String], address: &str) -> Result<()> {
    // Errors and the time line; not the list of every format.
    let quiet = "--msg-level=all=error,statusline=status";
    let status = Command::new("mpv").arg(quiet).args(options).arg("--").arg(address).status().map_err(|e| start_error("mpv", e))?;
    // 4: ended by a signal or by the user.
    if status.success() || matches!(status.code(), None | Some(4)) { Ok(()) } else { Err(format!("mpv: {status}")) }
}

fn act(key: &str, record: &Value) -> Result<()> {
    let address = record["url"].as_str().ok_or("the record has no url")?;
    let sites = env::var_os("XOCHIPILLI_SITES").filter(|s| !s.is_empty()).ok_or("XOCHIPILLI_SITES is not set")?;
    let own = base("XDG_CONFIG_HOME", ".config").join("xochipilli/sites");
    match play(Path::new(&sites), &own, address)? {
        Some(options) if key == "enter" => play_with_mpv(&options, address),
        _ => open_in_browser(address),
    }
}

fn get_picture(record: &Value, dir: &Path, n: usize) -> Option<PathBuf> {
    let url = picture(record)?;
    let file = dir.join(n.to_string());
    if !file.exists() {
        // fzf ends a preview that the cursor has left, so what is half there has another name.
        let part = dir.join(format!("{n}.{}", process::id()));
        let got = Command::new("curl")
            .args(["-sfg", "--proto", "=https,http", "--max-time", "10", "--max-filesize", PICTURE_MAX_BYTES, "-o"])
            .args([part.as_os_str(), "--url".as_ref(), url.as_ref()])
            .stdin(Stdio::null())
            .status();
        if !got.is_ok_and(|status| status.success()) || fs::rename(&part, &file).is_err() {
            return None;
        }
    }
    Some(file)
}

/// The words first and the picture below them: terminals differ in where a picture leaves the cursor.
fn preview(record: &Value, dir: &Path, n: usize) {
    println!("{}\n", title(record));
    let mut lines = 3;
    for key in ["author", "duration_text", "views_text", "published_text", "published_at"] {
        let value = field(record, key);
        if !value.is_empty() {
            println!("{value}");
            lines += 1;
        }
    }
    println!();
    let _ = io::stdout().flush();
    let size = |name: &str, default: usize| env::var(name).ok().and_then(|v| v.parse().ok()).unwrap_or(default);
    let columns = size("FZF_PREVIEW_COLUMNS", 40);
    let rows = size("FZF_PREVIEW_LINES", 20).saturating_sub(lines + title(record).chars().count() * 2 / columns.max(1));
    if rows < 2 {
        return;
    }
    if picture(record).is_none() {
        return;
    }
    let shown = get_picture(record, dir, n).is_some_and(|file| {
        Command::new("chafa").arg(format!("--size={columns}x{rows}")).arg(file).status().is_ok_and(|s| s.success())
    });
    if !shown {
        println!("(no picture)");
    }
}

fn records(value: Value, path: &Path) -> Result<Vec<Value>> {
    match value {
        Value::Array(records) if records.iter().all(Value::is_object) => Ok(records),
        _ => Err(format!("{} is not an array of records", path.display())),
    }
}

fn list(input: &Path) -> Result<()> {
    let records = records(json(input)?, input)?;
    if records.is_empty() {
        return Err(format!("no records in {}", input.display()));
    }
    let me = env::current_exe().map_err(|e| e.to_string())?;
    let dir = env::temp_dir().join(format!("xochipilli-view-{}", process::id()));
    fs::DirBuilder::new().mode(0o700).create(&dir).map_err(|e| format!("cannot make {}: {e}", dir.display()))?;
    let result = run_fzf(&records, &me, &dir);
    let _ = fs::remove_dir_all(&dir);
    result
}

fn run_fzf(records: &[Value], me: &Path, dir: &Path) -> Result<()> {
    let copy = Value::from(records.to_vec()).to_string();
    fs::write(dir.join("records.json"), copy).map_err(|e| e.to_string())?;
    let again = |what: &str| format!("\"${SELF}\" --{what} {{n}}");
    let mut fzf = Command::new("fzf")
        .args(["--reverse", "--no-multi", "--no-sort", "--prompt=> "])
        .arg("--header=Enter: play / open   Ctrl-O: browser   Esc: quit")
        .arg(format!("--preview={}", again("preview")))
        .arg("--preview-window=right,50%,wrap")
        .arg(format!("--bind=enter:execute:{}", again("enter")))
        .arg(format!("--bind=ctrl-o:execute:{}", again("browser")))
        .env("SHELL", "sh")
        .env(SELF, me)
        .env(DIR, dir)
        .stdin(Stdio::piped())
        .spawn()
        .map_err(|e| start_error("fzf", e))?;
    let rows: String = records.iter().map(|r| row(r) + "\n").collect();
    // fzf may be closed before it has read everything.
    let _ = fzf.stdin.take().expect("stdin is piped").write_all(rows.as_bytes());
    let status = fzf.wait().map_err(|e| e.to_string())?;
    // 130: Esc or Ctrl+C. 1: nothing matched.
    if matches!(status.code(), Some(0 | 1 | 130)) { Ok(()) } else { Err(format!("fzf: {status}")) }
}

fn from_fzf(what: &str, n: &str) -> Result<()> {
    // Nothing is under the cursor when nothing matches.
    let Ok(n) = n.parse::<usize>() else { return Ok(()) };
    let dir = PathBuf::from(env::var_os(DIR).ok_or("run by fzf only")?);
    let path = dir.join("records.json");
    let records = records(json(&path)?, &path)?;
    let record = records.get(n).ok_or("no such record")?;
    match what {
        "--preview" => preview(record, &dir, n),
        _ => {
            if let Err(error) = act(what.trim_start_matches('-'), record) {
                // The list comes back over the message at once, so wait.
                eprintln!("view: {}\nPress Enter to return.", plain(&error));
                let _ = io::stdin().lock().read_line(&mut String::new());
            }
        }
    }
    Ok(())
}

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    let result = match args.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        [what @ ("--preview" | "--enter" | "--browser"), n] => from_fzf(what, n),
        [what @ ("--preview" | "--enter" | "--browser")] => from_fzf(what, ""),
        [input] if !input.starts_with('-') => list(Path::new(input)),
        _ => {
            eprintln!("usage: view INDEX_JSON");
            process::exit(2);
        }
    };
    if let Err(error) = result {
        eprintln!("view: {error}");
        process::exit(1);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn a_row_is_one_plain_line() {
        let record = json!({"text": "猫\u{1b}[2J\n動画\u{9b}", "author": "A\tB", "duration_text": "1:02"});
        assert_eq!(row(&record), "猫 [2J 動画  [1:02 / A B]");
        assert_eq!(row(&json!({"url": "https://x.com/i/status/1", "text": null})), "https://x.com/i/status/1");
    }

    #[test]
    fn only_web_addresses_have_a_host() {
        assert_eq!(host("https://WWW.youtube.com:443/watch?v=a").as_deref(), Some("www.youtube.com"));
        for bad in ["file:///etc/passwd", "--help", "", "https://", "https://x.com@example.invalid/", "https://x.com\\@b/", "https://x.com/\n"] {
            assert_eq!(host(bad), None, "{bad:?}");
        }
    }

    #[test]
    fn a_picture_is_of_the_web() {
        let record = json!({"media": [{"url": "file:///etc/passwd"}, {"url": "https://example.invalid/a.jpg"}]});
        assert_eq!(picture(&record), Some("https://example.invalid/a.jpg"));
        assert_eq!(picture(&json!({"media": []})), None);
    }
}
