# External merge modules

Modules in this directory are user-supplied processors. The `merge.exs` runner only
fires one external executable; it does not parse or constrain the JSON exchanged by
that executable.

```text
elixir tools/merge/merge.exs <module> <input.json> <output.json> [module arguments...]
```

For example, the first module can be run with:

```text
elixir tools/merge/merge.exs tools/merge/modules/time_limit/target/debug/xochipilli-time-limit \
  tools/merge/modules/time_limit/examples/index.json /tmp/index.filtered.json
```

The runner does not decide what should be hidden, kept, classified, or scored. The
external program owns its input/output contract and policy. Examples such as an
NG-user processor belong here and are examples only; they are not recommended
operating policies.

## Planned modules

- `ng_user`: hide records whose author matches a user dictionary.
- `ng_word`: hide records matching a word or regular-expression dictionary.
- `classify`: add a user-defined classification.
- `deduplicate`: remove records with repeated stable IDs.
- `time_limit`: example Rust module that removes records whose numeric `time` is at
  least 30 minutes.
