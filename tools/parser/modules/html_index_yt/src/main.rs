//! A saved YouTube page to an array of xochipilli.index.v1 records.
//!
//! YouTube puts the page's data in the HTML as JSON; that is read, not the markup. A video's own page
//! gives one record, the video; any other page gives the videos it lists, in order. What was added to the
//! page later by scrolling is not in that JSON; `--next` tells how to ask for it, and the answer, which is
//! JSON alone, is read like a page.

use serde_json::{json, Value};
use std::{collections::HashSet, env, fs, path::Path, process};

const CONTEXT: &str = "\"INNERTUBE_CONTEXT\":";

const LISTED: [&str; 5] = [
    "videoRenderer",
    "compactVideoRenderer",
    "gridVideoRenderer",
    "playlistVideoRenderer",
    "lockupViewModel",
];

fn fail(message: impl AsRef<str>) -> ! {
    eprintln!("html_index_yt: {}", message.as_ref());
    process::exit(2);
}

/// The JSON object assigned to a variable of the page.
fn embedded(html: &str, variable: &str) -> Option<Value> {
    let marker = format!("{variable} = ");
    html.match_indices(&marker).find_map(|(at, _)| {
        let rest = &html[at + marker.len()..];
        let value = serde_json::Deserializer::from_str(rest).into_iter::<Value>().next()?.ok()?;
        value.is_object().then_some(value)
    })
}

/// A text of YouTube's: {simpleText}, {runs: [{text}]} or {content}.
fn text(value: &Value) -> Option<String> {
    if let Some(s) = value["simpleText"].as_str().or_else(|| value["content"].as_str()) {
        return Some(s.to_string());
    }
    let runs = value["runs"].as_array()?;
    Some(runs.iter().filter_map(|run| run["text"].as_str()).collect())
}

/// The first string under a key, anywhere below, that passes.
fn find<'a>(value: &'a Value, key: &str, pass: &dyn Fn(&str) -> bool) -> Option<&'a str> {
    match value {
        Value::Object(map) => map
            .get(key)
            .and_then(Value::as_str)
            .filter(|s| pass(s))
            .or_else(|| map.values().find_map(|v| find(v, key, pass))),
        Value::Array(list) => list.iter().find_map(|v| find(v, key, pass)),
        _ => None,
    }
}

fn channel(value: &Value) -> Option<&str> {
    find(value, "browseId", &|id| id.starts_with("UC"))
}

/// The widest of a list of images.
fn image(list: &Value) -> Option<&str> {
    list.as_array()?
        .iter()
        .max_by_key(|image| image["width"].as_u64().unwrap_or(0))?["url"]
        .as_str()
}

struct Video<'a> {
    id: &'a str,
    title: Option<String>,
    author: Option<String>,
    author_id: Option<&'a str>,
    published_at: Option<&'a str>,
    thumbnail: Option<&'a str>,
    extra: Vec<(&'static str, Option<String>)>,
}

fn record(video: Video, artifact: &str) -> Value {
    let media: Vec<Value> = video
        .thumbnail
        .iter()
        .map(|url| json!({"kind": "thumbnail", "url": url}))
        .collect();
    let mut record = json!({
        "schema": "xochipilli.index.v1",
        "site": "yt",
        "id": video.id,
        "url": format!("https://www.youtube.com/watch?v={}", video.id),
        "author": video.author,
        "author_id": video.author_id,
        "text": video.title,
        "published_at": video.published_at,
        "media": media,
        "source": {"artifact": artifact},
    });
    for (key, value) in video.extra {
        if let Some(value) = value {
            record[key] = Value::String(value);
        }
    }
    record
}

fn from_renderer<'a>(v: &'a Value) -> Option<Video<'a>> {
    let byline = ["ownerText", "longBylineText", "shortBylineText"]
        .iter()
        .map(|key| &v[*key])
        .find(|b| !b.is_null())
        .unwrap_or(&Value::Null);
    Some(Video {
        id: v["videoId"].as_str()?,
        title: text(&v["title"]),
        author: text(byline),
        author_id: channel(byline),
        published_at: None,
        thumbnail: image(&v["thumbnail"]["thumbnails"]),
        extra: vec![
            ("duration_text", text(&v["lengthText"])),
            ("views_text", text(&v["viewCountText"])),
            ("published_text", text(&v["publishedTimeText"])),
        ],
    })
}

fn from_lockup<'a>(v: &'a Value) -> Option<Video<'a>> {
    if v["contentType"].as_str()? != "LOCKUP_CONTENT_TYPE_VIDEO" {
        return None;
    }
    let metadata = &v["metadata"]["lockupMetadataViewModel"];
    let rows = &metadata["metadata"]["contentMetadataViewModel"]["metadataRows"];
    let part = |row: usize, part: usize| text(&rows[row]["metadataParts"][part]["text"]);
    let picture = &v["contentImage"]["thumbnailViewModel"];
    let is_time = |s: &str| s.contains(':') && s.chars().all(|c| c.is_ascii_digit() || c == ':');
    Some(Video {
        id: v["contentId"].as_str()?,
        title: text(&metadata["title"]),
        author: part(0, 0),
        author_id: channel(metadata),
        published_at: None,
        thumbnail: image(&picture["image"]["sources"]),
        extra: vec![
            ("duration_text", find(&picture["overlays"], "text", &is_time).map(String::from)),
            ("views_text", part(1, 0)),
            ("published_text", part(1, 1)),
        ],
    })
}

fn listed(value: &Value, artifact: &str, seen: &mut HashSet<String>, out: &mut Vec<Value>) {
    match value {
        Value::Array(list) => list.iter().for_each(|v| listed(v, artifact, seen, out)),
        Value::Object(map) => map.iter().for_each(|(key, v)| {
            if key == "adSlotRenderer" {
                return;
            }
            if !LISTED.contains(&key.as_str()) {
                return listed(v, artifact, seen, out);
            }
            let video = if key == "lockupViewModel" { from_lockup(v) } else { from_renderer(v) };
            if let Some(video) = video {
                if seen.insert(video.id.to_string()) {
                    out.push(record(video, artifact));
                }
            }
        }),
        _ => {}
    }
}

fn clock(seconds: u64) -> String {
    let (h, m, s) = (seconds / 3600, seconds / 60 % 60, seconds % 60);
    if h > 0 { format!("{h}:{m:02}:{s:02}") } else { format!("{m}:{s:02}") }
}

/// The video of a video's own page.
fn own(player: &Value, artifact: &str) -> Option<Value> {
    let details = &player["videoDetails"];
    let published = &player["microformat"]["playerMicroformatRenderer"]["publishDate"];
    let string = |value: &Value| value.as_str().map(String::from);
    Some(record(
        Video {
            id: details["videoId"].as_str()?,
            title: string(&details["title"]),
            author: string(&details["author"]),
            author_id: details["channelId"].as_str(),
            published_at: published.as_str(),
            thumbnail: image(&details["thumbnail"]["thumbnails"]),
            extra: vec![
                ("description", string(&details["shortDescription"])),
                (
                    "duration_text",
                    details["lengthSeconds"].as_str().and_then(|s| s.parse().ok()).map(clock),
                ),
                ("views_text", string(&details["viewCount"])),
            ],
        },
        artifact,
    ))
}

/// The values under a key, anywhere below.
fn under<'a>(value: &'a Value, key: &str, out: &mut Vec<&'a Value>) {
    match value {
        Value::Object(map) => map.iter().for_each(|(k, v)| {
            if k == key {
                out.push(v);
            }
            under(v, key, out);
        }),
        Value::Array(list) => list.iter().for_each(|v| under(v, key, out)),
        _ => {}
    }
}

/// What YouTube's own page asks for when a search is scrolled to its end: the path and the body of the
/// request. None after the last results. The client's description is in the first page only.
fn next(first: &str, last: &str) -> Option<Value> {
    let at = first.find(CONTEXT)? + CONTEXT.len();
    let context = serde_json::Deserializer::from_str(&first[at..]).into_iter::<Value>().next()?.ok()?;
    let client: serde_json::Map<String, Value> = ["clientName", "clientVersion", "hl", "gl", "visitorData"]
        .iter()
        .filter_map(|key| Some((key.to_string(), context["client"].get(*key)?.clone())))
        .collect();
    let data = serde_json::from_str(last).ok().or_else(|| embedded(last, "ytInitialData"))?;
    let mut items = Vec::new();
    under(&data, "continuationItemRenderer", &mut items);
    let command = items
        .iter()
        .map(|item| &item["continuationEndpoint"]["continuationCommand"])
        .find(|command| command["request"] == "CONTINUATION_REQUEST_TYPE_SEARCH")?;
    Some(json!({
        "path": "/youtubei/v1/search",
        "body": {"context": {"client": client}, "continuation": command["token"].as_str()?},
    }))
}

fn index(html: &str, artifact: &str) -> Result<Vec<Value>, String> {
    if let Some(record) = embedded(html, "ytInitialPlayerResponse").and_then(|p| own(&p, artifact)) {
        return Ok(vec![record]);
    }
    let data = serde_json::from_str(html)
        .ok()
        .or_else(|| embedded(html, "ytInitialData"))
        .ok_or("no ytInitialData in the page (a consent or login page, or YouTube has changed)")?;
    let mut out = Vec::new();
    listed(&data, artifact, &mut HashSet::new(), &mut out);
    Ok(out)
}

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    if let [flag, first, last] = args.as_slice() {
        if flag == "--next" {
            let read = |path| fs::read_to_string(path).unwrap_or_else(|e| fail(format!("cannot read {path}: {e}")));
            if let Some(request) = next(&read(first), &read(last)) {
                println!("{request}");
            }
            return;
        }
    }
    let [input, output] = args.as_slice() else {
        fail("usage: html_index_yt PAGE OUTPUT_JSON, or --next FIRST_PAGE LAST_PAGE");
    };
    let bytes = fs::read(input).unwrap_or_else(|error| fail(format!("cannot read {input}: {error}")));
    let artifact = Path::new(input).file_name().unwrap_or_default().to_string_lossy();
    let records = index(&String::from_utf8_lossy(&bytes), &artifact).unwrap_or_else(|error| fail(error));
    if records.is_empty() {
        eprintln!("html_index_yt: the page lists no videos");
    }
    let json = serde_json::to_string_pretty(&records).expect("records are JSON");
    fs::write(output, json + "\n").unwrap_or_else(|error| fail(format!("cannot write {output}: {error}")));
}

#[cfg(test)]
mod tests {
    use super::*;

    fn page(variable: &str, value: Value) -> String {
        format!("<html><script>var {variable} = {value};</script><script>var x = 1;</script></html>")
    }

    #[test]
    fn a_search_page_gives_its_videos_in_order_and_once() {
        let video = json!({"videoRenderer": {
            "videoId": "aaaaaaaaaaa", "title": {"runs": [{"text": "一つ目 "}, {"text": "};"}]},
            "ownerText": {"runs": [{"text": "Alice", "navigationEndpoint": {"browseEndpoint": {"browseId": "UCalice"}}}]},
            "lengthText": {"simpleText": "12:34"}, "publishedTimeText": {"simpleText": "3 days ago"},
            "thumbnail": {"thumbnails": [{"url": "https://example.invalid/s", "width": 1}, {"url": "https://example.invalid/l", "width": 2}]}}});
        let ad = json!({"adSlotRenderer": {"videoRenderer": {"videoId": "ddddddddddd"}}});
        let lockup = json!({"lockupViewModel": {
            "contentId": "bbbbbbbbbbb", "contentType": "LOCKUP_CONTENT_TYPE_VIDEO",
            "contentImage": {"thumbnailViewModel": {"overlays": [{"badge": {"text": "LIVE"}}, {"badge": {"text": "1:02:03"}}]}},
            "metadata": {"lockupMetadataViewModel": {"title": {"content": "Two"}, "metadata": {"contentMetadataViewModel": {"metadataRows": [
                {"metadataParts": [{"text": {"content": "Bob"}}]},
                {"metadataParts": [{"text": {"content": "5 views"}}, {"text": {"content": "1 day ago"}}]}]}}}}}});
        let list = json!({"lockupViewModel": {"contentId": "PLx", "contentType": "LOCKUP_CONTENT_TYPE_PLAYLIST"}});
        let html = page("ytInitialData", json!({"contents": [ad, video, lockup, list, video]}));
        let records = index(&html, "page.html").unwrap();
        assert_eq!(records.len(), 2);
        assert_eq!(records[0]["text"], "一つ目 };");
        assert_eq!(records[0]["author_id"], "UCalice");
        assert_eq!(records[0]["media"][0]["url"], "https://example.invalid/l");
        assert_eq!(records[0]["published_at"], Value::Null);
        assert_eq!(records[0]["published_text"], "3 days ago");
        assert_eq!(records[1]["id"], "bbbbbbbbbbb");
        assert_eq!(records[1]["author"], "Bob");
        assert_eq!(records[1]["duration_text"], "1:02:03");
        assert_eq!(records[1]["views_text"], "5 views");
    }

    #[test]
    fn a_videos_own_page_gives_that_video_only() {
        let player = json!({"videoDetails": {"videoId": "ccccccccccc", "title": "Three", "author": "Carol",
            "channelId": "UCcarol", "lengthSeconds": "3661", "shortDescription": "about"},
            "microformat": {"playerMicroformatRenderer": {"publishDate": "2026-01-02"}}});
        let related = json!({"videoRenderer": {"videoId": "aaaaaaaaaaa"}});
        let html = page("ytInitialPlayerResponse", player) + &page("ytInitialData", related);
        let records = index(&html, "page.html").unwrap();
        assert_eq!(records.len(), 1);
        assert_eq!(records[0]["duration_text"], "1:01:01");
        assert_eq!(records[0]["published_at"], "2026-01-02");
        assert_eq!(records[0]["description"], "about");
    }

    #[test]
    fn the_next_results_are_asked_for_and_read() {
        let item = |request: &str, token: &str| json!({"continuationItemRenderer": {"continuationEndpoint": {
            "continuationCommand": {"request": request, "token": token}}}});
        let chip = json!({"navigationEndpoint": {"continuationCommand": {
            "request": "CONTINUATION_REQUEST_TYPE_SEARCH", "token": "chip"}}});
        let data = json!({"a": chip, "contents": [item("OTHER", "x"), item("CONTINUATION_REQUEST_TYPE_SEARCH", "t1")]});
        let context = json!({"client": {"clientName": "WEB", "remoteHost": "192.0.2.1"}});
        let first = page("ytInitialData", data) + &format!("<script>ytcfg.set({{\"INNERTUBE_CONTEXT\":{context}}});</script>");
        let request = next(&first, &first).unwrap();
        assert_eq!(request["body"], json!({"context": {"client": {"clientName": "WEB"}}, "continuation": "t1"}));
        let answer = json!({"commands": [{"videoRenderer": {"videoId": "aaaaaaaaaaa"}}]}).to_string();
        assert_eq!(index(&answer, "page-2.json").unwrap()[0]["id"], "aaaaaaaaaaa");
        assert_eq!(next(&first, &answer), None);
    }

    #[test]
    fn a_page_without_the_data_is_an_error() {
        assert!(index("<html>consent</html>", "page.html").is_err());
    }
}
