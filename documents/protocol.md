# Protocol

This is the initial data contract between the tool areas. Fields may grow, but a
breaking change requires a decision record and fixture updates.

## Places on disk

| Place | What | Removed by |
|---|---|---|
| `~/.config/xochipilli/sites/<site>.json` | the user's own settings, laid over `sites/<site>.json` | the user |
| `~/.local/share/xochipilli/profiles/<site>/<session>/` | a session's browser profile, written by the browser | `session forget` |
| `~/.cache/xochipilli/captures/<site>/<time>/` | captures, unless `--out` says otherwise | `session logout` |

`XDG_CONFIG_HOME`, `XDG_DATA_HOME`, and `XDG_CACHE_HOME` are followed. Handoffs, parser
output, and filtered output go where the user writes them.

## Site settings

| Key | Meaning |
|---|---|
| `hosts` | the hosts that are this site |
| `home` | the page `session login` opens |
| `search` | the address of a search; `{query}` is the words, encoded |
| `items` | `match` (a regular expression whose first group is the id) and `url` (`{id}`): one address for one item |
| `item_selector` | a CSS selector that counts the items of a page |
| `login` | whether a capture is refused without a session |
| `session` | the session to use when none is given (for the user's own file) |
| `limits` | `max_seconds` (1–600), `max_items`, `max_scrolls`, `wait_ms` (between looks at the page) |

## URL handoff

Discovery writes a reviewable handoff for capture, one JSON object a line. The initial
envelope is:

```json
{
  "kind": "xochipilli.url-handoff.v1",
  "site": "yt",
  "address": "https://example.invalid/...",
  "source": {"kind": "search", "value": "query"},
  "adapter": "yt"
}
```

`source.kind` is `search`, `url`, `list`, or `index`. `address`, `site`, and `adapter`
are the small common boundary. Search, bookmark, and
personal-list details remain site-specific. The user may inspect or edit the handoff
before capture consumes it.

## Browser artifact

The browsing step writes a user-selected temporary directory containing at least:

- `page.html` — the captured HTML document;
- `metadata.json` — `site`, `address`, `final_url`, `title`, `captured_at`, `session`,
  `items`, `scrolls`, and `stopped_by` (`items`, `seconds`, `settled`, or `user`);
- optional media or screenshot files, referenced by metadata rather than embedded in
  conditions.

Credentials, cookies, browser profiles, and session tokens are never part of this
artifact contract.

## Parser output

The parser emits JSON or JSONL records. The first common record shape is:

```json
{
  "schema": "xochipilli.index.v1",
  "site": "yt",
  "id": "stable-site-id",
  "url": "https://example.invalid/item",
  "author": "display name",
  "author_id": "optional-stable-author-id",
  "text": "visible text",
  "published_at": null,
  "media": [],
  "source": {"artifact": "page.html"}
}
```

Site-specific fields may be added, but viewers and merge modules should be able to
operate on the common fields. Missing values are represented as `null`, an empty list,
or an omitted optional field according to the parser's documented choice; they are not
silently guessed.

`html_index_yt` adds `duration_text`, `views_text`, `published_text`, and, for a video's
own page, `description`. They are YouTube's words in the language of the page: “3 days
ago” is not turned into a date, and `published_at` is `null` unless the page gives one.
A video's own page gives one record; any other page gives the videos it lists. Records
come from the JSON YouTube embeds in the page, so videos added by scrolling are not
among them.

## Launchers and modules

`parser.exs` and `merge.exs` are the same launcher (`tools/lib/launch.exs`):
`MODULE INPUT OUTPUT [MODULE_ARGUMENT ...]`. `merge.exs` does not parse the data. It launches an external executable and passes the
input and output paths, plus optional module arguments:

```text
elixir tools/merge/merge.exs MODULE INPUT_JSON OUTPUT_JSON [MODULE_ARGUMENT ...]
```

The module's stdout, stderr, and exit status are passed through on their own channels.
The launchers themselves exit with 2 for wrong usage and 127 when the module is not found or
not executable.

The module owns the JSON shape and policy. It may filter, annotate, classify, or
deduplicate; the launcher does not decide which of those policies is appropriate.

The first module, `time_limit`, accepts a top-level array of objects with numeric
`time` values interpreted as elapsed minutes. It excludes values at least 30 and writes
the resulting array to `OUTPUT_JSON`. This is a module-specific contract, not a
repository-wide JSON requirement.

## Viewer boundary

Viewers consume parser or merge output and should not mutate the source artifact.
Actions such as opening a link, opening an image in a new browser tab, or saving media
are explicit actions selected by the user. A viewer must make clear when it is handing
an action to an external browser or desktop tool.

`tools/viewer/gophertube_list.exs` writes YouTube records as the JSON Lines that
`gophertube --list` reads (an option of the fork). The JSON itself opens in VisiData.
