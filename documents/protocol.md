# Protocol

This is the initial data contract between the tool areas. Fields may grow, but a
breaking change requires a decision record and fixture updates.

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

## Merge module

`merge` passes parsed data and a user-supplied conditions value to an external module:

```elixir
process(data, conditions) -> {:ok, data} | {:error, reason}
```

The runner writes the result to a user-selected name only after a successful return.
The module may filter, annotate, classify, or deduplicate; the runner does not decide
which of those policies is appropriate.

## Viewer boundary

Viewers consume parser or merge output and should not mutate the source artifact.
Actions such as opening a link, opening an image in a new browser tab, or saving media
are explicit actions selected by the user. A viewer must make clear when it is handing
an action to an external browser or desktop tool.
