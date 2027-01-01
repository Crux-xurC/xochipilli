# Protocol

This is the initial data contract between the tool areas. Fields may grow, but a
breaking change requires a decision record and fixture updates.

## Places on disk

| Place | What | Removed by |
|---|---|---|
| `~/.config/xochipilli/sites/<site>.json` | the user's own settings, laid over `sites/<site>.json` | the user |
| `~/.config/xochipilli/nd/lists/` | reference lists, such as `ng-name-list.json` | the user |
| `~/.config/xochipilli/nd/catalog/` | the user's own `nd` programs, laid over `tools/nd_tools/catalog/` | the user |
| `~/.local/share/xochipilli/profiles/<site>/<session>/` | a session's browser profile, written by the browser | `session forget` |
| `~/.cache/xochipilli/captures/<site>/<time>/` | searches and captures, unless `--out` says otherwise | `clean`, or `session logout` for one site |

`XDG_CONFIG_HOME`, `XDG_DATA_HOME`, and `XDG_CACHE_HOME` are followed. Handoffs, parser
output, and filtered output go where the user writes them.

## Site settings

| Key | Meaning |
|---|---|
| `hosts` | the hosts that are this site |
| `home` | the page `session login` opens |
| `search` | the address of a search; `{query}` is the words, encoded |
| `search_parser` | the parser of a search's page; with it, `search` works for the site |
| `play` | the options for mpv; with it, `view` plays the site's items on Enter |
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

- `page.html` — the captured HTML document (after `search`, the HTML as it was sent);
- `metadata.json` — `site`, `address`, `final_url`, `title`, `captured_at`, `session`,
  `items`, `scrolls`, and `stopped_by` (`items`, `seconds`, `settled`, or `user`); after `search`, `site`, `address`, `final_url`,
  `query`, and `captured_at` only;
- optional media or screenshot files, referenced by metadata rather than embedded in
  conditions.

Credentials, cookies, browser profiles, and session tokens are never part of this
artifact contract.

## Parser output

The parser emits one JSON array of records. The common record shape is:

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

Site-specific fields may be added, but viewers and `nd` modules should be able to
operate on the common fields. Missing values are represented as `null`, an empty list,
or an omitted optional field according to the parser's documented choice; they are not
silently guessed.

`html_index_yt` adds `duration_text`, `views_text`, `published_text`, and, for a video's
own page, `description`. They are YouTube's words in the language of the page: “3 days
ago” is not turned into a date, and `published_at` is `null` unless the page gives one.
A video's own page gives one record; any other page gives the videos it lists. Records
come from the JSON YouTube embeds in the page, so videos added by scrolling are not
among them.

## The path of the records

```text
page.html → parser → index.json → [nd → index.json] ... → view, open, or discover pick
```

`search` gives the first `index.json` in one step, for a site with a `search_parser`. With
`--max`, it calls that parser as `PARSER --next FIRST_PAGE LAST_PAGE`, which prints
`{"path": ..., "body": ...}` for a POST to the same site, or nothing after the last results;
the answer is saved as `page-N.json` and read by the same parser. The guide puts the results
of its `nd` steps beside `index.json`, as `short-1.json`, `short-2.json`, and so on.

Everything after the parser reads the same thing: one JSON array of
`xochipilli.index.v1` records. An `nd` step (narrow down) writes what it reads, so there may
be none, one, or several, in any order, and each result is a file to look at.

## Launchers and modules

`parser.exs` and `nd.exs` are the same launcher (`tools/lib/launch.exs`):

```text
xochipilli parser MODULE PAGE_HTML OUTPUT_JSON [MODULE_ARGUMENT ...]
xochipilli nd     MODULE INPUT_JSON OUTPUT_JSON [MODULE_ARGUMENT ...]
```

It starts an external executable with the paths and arguments, and interprets neither
file. The module's stdout, stderr, and exit status are passed through on their own
channels. The launcher itself exits with 2 for wrong usage and 127 when the module is not
found or not executable.

What an `nd` module keeps to, the catalog, and the form of a reference list are in
[`../tools/nd_tools/README.md`](../tools/nd_tools/README.md). The policy is the module's; the
launcher does not check that a module keeps to the shape.

## Viewer boundary

Viewers consume parser or `nd` output and should not mutate the source artifact.
Actions such as opening a link, opening an image in a new browser tab, or saving media
are explicit actions selected by the user. A viewer must make clear when it is handing
an action to an external browser or desktop tool.

`tools/viewer/open.exs` (`open INDEX_JSON ID`) gives the `url` of the record with that `id`
to `xdg-open`, or to the program `XOCHIPILLI_OPENER` names, as its one argument. The
address must be of a host in `sites/`, and an item's address is given in the form there. It
exits with 1 when the opener fails within two seconds, and does not wait longer for it.

`view INDEX_JSON` reads `text`, `url`, `author`, `duration_text`, `views_text`,
`published_text`, `published_at`, and the first http(s) `url` in `media`. It is started by
`bin/xochipilli`, not by `main.exs`, and needs fzf; chafa and curl for pictures; mpv and
yt-dlp to play. Only an address of a host in `sites/` is played or opened. The JSON itself
opens in VisiData.
