# External merge modules

Modules in this directory are user-supplied processors. The `merge` runner will load
one and call its small contract:

```elixir
process(data, conditions) -> {:ok, data} | {:error, reason}
```

The runner does not decide what should be hidden, kept, classified, or scored.
Examples such as an NG-user processor belong here and are examples only; they are not
recommended operating policies.

## Planned modules

- `ng_user`: hide records whose author matches a user dictionary.
- `ng_word`: hide records matching a word or regular-expression dictionary.
- `classify`: add a user-defined classification.
- `deduplicate`: remove records with repeated stable IDs.
