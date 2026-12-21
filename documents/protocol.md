# Protocol

This is the initial data contract between the tool areas. Fields may grow, but a
breaking change requires a decision record and fixture updates.

## Session and cache boundary

Session state is referenced by a site and a user-selected session name. Credentials,
cookies, browser profiles, and session tokens are owned by the browser integration and
are not part of the repository protocol. Xochipilli-owned transient data belongs under
its own XDG state/cache namespace. `logout` may remove that namespace's derived data;
deleting a browser profile is a separate explicit operation.

## URL handoff

Discovery writes a reviewable handoff for capture. The initial envelope is:

```json
{
  "kind": "xochipilli.url-handoff.v1",
  "site": "yt",
  "address": "https://example.invalid/...",
  "source": {"kind": "search", "value": "query"},
  "adapter": "yt"
}
```

`address`, `site`, and `adapter` are the small common boundary. Search, bookmark, and
personal-list details remain site-specific. The user may inspect or edit the handoff
before capture consumes it.

## Browser artifact

The browsing step writes a user-selected temporary directory containing at least:

- `page.html` — the captured HTML document;
- `metadata.json` — source URL, site suffix, capture time, and optional title;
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

## Merge launcher and module

`merge.exs` does not parse the data. It launches an external executable and passes the
input and output paths, plus optional module arguments:

```text
elixir tools/merge/merge.exs MODULE INPUT_JSON OUTPUT_JSON [MODULE_ARGUMENT ...]
```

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
