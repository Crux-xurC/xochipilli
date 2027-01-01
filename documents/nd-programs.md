# Writing and sharing nd programs

An `nd` program (narrow down) stands between a parser and the viewer. It turns JSON into JSON
of the same shape, so any number of them, or none, can be used in any order:

```text
search or parser → index.json → [program → short.json] ... → view
```

Three things make up a choice in the guide, and none knows the others' insides:

| Thing | What it is | Where |
|---|---|---|
| program | an executable: paths in, a file out | anywhere |
| catalog entry | the name to show, the program, the argument it wants | `tools/nd_tools/catalog/`, `~/.config/xochipilli/nd/catalog/` |
| reference list | the user's own entries, with reasons | `~/.config/xochipilli/nd/lists/` |

## What a program keeps to

It is run as `PROGRAM INPUT_JSON OUTPUT_JSON [ARGUMENT]`, in any language.

1. It reads an array of `xochipilli.index.v1` records
   ([the fields](protocol.md#parser-output)) and writes one.
2. The records it keeps stay whole and in order, with the fields it does not know. It may add
   fields of its own; it does not change the common ones.
3. A record that lacks what it looks at is kept. Any field but `url` may be `null` or missing.
4. It says on stderr what it removed and why, and last how many it kept. Stdout stays empty.
5. It exits with 0 when it has written the output. When the input or its argument is not as it
   should be, it says so, writes nothing, and exits with another status.
6. It does not change its input or its list, ask questions, or wait for input.

Texts come from web pages. Take control characters out before printing them to the terminal.

## Writing one

This one removes records whose text an earlier record already had. Save it as
`~/.config/xochipilli/nd/programs/same-text/same-text`, and make it executable (`chmod +x`).

```python
#!/usr/bin/env python3
"""Removes records whose text an earlier record already had."""
import json
import sys


def plain(text):
    return "".join(c if c.isprintable() else " " for c in text)


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: same-text INPUT_JSON OUTPUT_JSON")
    try:
        with open(sys.argv[1], encoding="utf-8") as file:
            records = json.load(file)
    except (OSError, ValueError) as error:
        sys.exit(f"same-text: cannot read {sys.argv[1]}: {error}")
    if not isinstance(records, list) or not all(isinstance(r, dict) for r in records):
        sys.exit("same-text: the input is not an array of records")

    seen, kept = set(), []
    for record in records:
        text = record.get("text")
        if text and text in seen:
            print(f"same-text: removed: {plain(text)}", file=sys.stderr)
            continue
        seen.add(text)
        kept.append(record)

    with open(sys.argv[2], "w", encoding="utf-8") as file:
        json.dump(kept, file, ensure_ascii=False, indent=2)
    print(f"same-text: kept {len(kept)} of {len(records)}", file=sys.stderr)


main()
```

Try it by its path, before it is in any catalog:

```text
xochipilli nd ~/.config/xochipilli/nd/programs/same-text/same-text index.json short.json
```

## Putting it in the catalog

Save this as `~/.config/xochipilli/nd/catalog/same-text.json`. The guide and
`xochipilli nd --list` offer it from then on; no program of Xochipilli's is changed.

```json
{
  "name": "same-text",
  "program": "../programs/same-text/same-text",
  "about": "repeated texts"
}
```

- `name`: letters, digits, `_` and `-`.
- `program`: a name on `PATH`, or, with a slash in it, a path from the directory of this file.
- `about`: what it removes, in a few words.
- `argument`: what the guide asks for and hands over after the two paths. Left out, there is none.
  - `{"number": {"ask": "...", "default": 30, "min": 1, "max": 100}}`: a whole number.
  - `{"list": "my-list"}`: the path of the reference list `my-list.json`.

An entry of the user's replaces the shipped one of the same file name.

## Reference lists

A list is an array of entries with a `match` and, if wanted, a `reason`:

```json
[
  {"match": "切り抜き", "reason": "only the original channels"}
]
```

Edit the file, or `xochipilli nd --add LIST MATCH [REASON]`. What `match` is compared with is
the program's to say. A program shows the `reason` with every record an entry removes, and
refuses a malformed list: skipping an entry would let through what was meant to go.

A program is given a path, so the same program can serve several lists. Each needs only an
entry in the catalog:

```json
{
  "name": "ng-word-music",
  "program": "ng-word",
  "about": "words in music-list",
  "argument": { "list": "music-list" }
}
```

## Sharing a program

Share a directory, in a Git repository of its own for instance:

```text
same-text/
  same-text           the program
  catalog.json        the entry, with "program": "../programs/same-text/same-text"
  README.md           what it removes, its argument, what has to be installed, the license
  example.json        a few made-up records to try it on; no real posts
```

To use one from somebody else:

1. Put the directory at `~/.config/xochipilli/nd/programs/same-text/`.
2. Read the program. It runs with all of your rights, and nothing confines it.
3. Try it on its `example.json`, and look at what it says it removed.
4. Copy its `catalog.json` to `~/.config/xochipilli/nd/catalog/same-text.json`.

To remove it, delete the two. A program meant for everyone can be proposed for this repository
instead: under `tools/nd_tools/modules/`, with an entry in `tools/nd_tools/catalog/`, a line in
`flake.nix` that builds it, and a test on synthetic records.

## Sharing a list

Sharing a program shares a way of choosing; sharing a list shares a judgement. It can be done, and
is not recommended without thought (see [`scope.md`](scope.md)).

- **Giving.** Do not publish a list of people: `ng-name-list` with its reasons says who you avoid
  and why. A list of words is another matter; read its reasons once more before it leaves you.
- **Taking.** Read every entry. Keep the list under a name of its own with its own catalog entry, as
  `ng-word-music` above, and do not mix it into yours: it is then a step of its own, whose
  removals are seen apart from yours, and it can be dropped as one file.
