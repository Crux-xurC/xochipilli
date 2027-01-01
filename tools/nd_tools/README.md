# nd_tools

Tools that narrow down (nd) a parser's records before a viewer shows them. Each is a
program that turns JSON into JSON of the same shape, so any number of them, or none, can
stand between the parser and the viewer:

```text
parser → index.json → [nd MODULE → index.json] ... → viewer / open / discover pick
```

```text
xochipilli nd MODULE INPUT_JSON OUTPUT_JSON [MODULE_ARGUMENT ...]
```

`nd.exs` starts the module and interprets neither file. What to remove is the module's and
the user's to say; a module here is an example, not a recommended policy.

## What a module keeps to

1. It reads an array of `xochipilli.index.v1` records and writes one.
2. The records it keeps stay whole and in order, with the fields it does not know. It may
   add fields of its own; it does not change the common ones.
3. A record that lacks what the module looks at is kept.
4. It says on stderr how many records it kept, and exits with a status other than 0,
   writing nothing, when the input is not as in 1.

The module may be in any language, and need not be in this directory: `MODULE` is a name
on `PATH` or a path with a slash.

## Modules

- `time-limit [MINUTES]` (`modules/time_limit`): removes videos of 30 minutes or longer, or
  of the limit given. In `nix develop`:
  `bin/xochipilli nd time-limit tools/nd_tools/modules/time_limit/examples/index.json OUTPUT_JSON`

- `ng-name LIST_JSON` (`modules/ng`): removes records whose author's id, or whole name shown,
  is in the list. An id (YouTube's begins with `UC`) is the better entry: a name can be
  changed, and can be two people's.
- `ng-word LIST_JSON` (`modules/ng`): removes records with an entry of the list anywhere in the
  text or description. Neither looks at the case of letters in names and words.

## The catalog

What the guide and `nd --list` offer is what `catalog/*.json` describes, here and in the
user's `~/.config/xochipilli/nd/catalog/`; a file of the user's replaces one of the same name.
To add a program, put a file there; nothing else names the programs.

```json
{ "name": "ng-word", "program": "ng-word", "about": "words in ng-word-list",
  "argument": { "list": "ng-word-list" } }
```

`program` is a name on `PATH`, or a path from the file when it has a slash. `argument` is what
is asked for and handed over after the two paths: `{"list": NAME}`, the path of a reference
list; `{"number": {"ask", "default", "min", "max"}}`, a whole number; or left out.

## Reference lists

A list is the user's JSON, outside Git, in `~/.config/xochipilli/nd/lists/NAME.json`. A program
is given its path and knows nothing of the directory, so any program may use any list.

```json
[
  {"match": "切り抜き", "reason": "only the original channels"}
]
```

`reason` may be left out; it is shown with every record the entry removes. Edit the file, or
`xochipilli nd --add ng-word-list 切り抜き "only the original channels"`.

## Planned

- `classify`: add a user-defined classification.
- `deduplicate`: remove records with repeated ids.
