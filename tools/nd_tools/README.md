# nd_tools

Narrowing down (`nd`): programs that turn a parser's records into fewer records of the same
shape, before a viewer shows them. How they fit together, and how to write and share one, is in
[`../../documents/nd-programs.md`](../../documents/nd-programs.md).

- `nd.exs`: starts a program (`nd PROGRAM INPUT_JSON OUTPUT_JSON [ARGUMENT]`) and interprets
  neither file; `nd --list` shows the catalog, `nd --add LIST MATCH [REASON]` adds to a list.
- `catalog/`: an entry for each program the guide offers.
- `modules/`: the programs that come with Xochipilli. They are examples, not a recommended policy.

| Program | Argument | Removes |
|---|---|---|
| `time-limit` (`modules/time_limit`) | minutes, 30 when left out | videos that long or longer, by `duration_text` |
| `ng-name` (`modules/ng`) | a reference list | records whose `author_id`, or whole `author`, is in the list |
| `ng-word` (`modules/ng`) | a reference list | records with an entry anywhere in `text` or `description` |

An id (YouTube's begins with `UC`) is a better entry for `ng-name` than a name, which can be changed
and can be two people's. The case of letters does not matter in names and words.

Planned: `classify`, which adds a classification of the user's, and `deduplicate`, which removes
records with repeated ids.
