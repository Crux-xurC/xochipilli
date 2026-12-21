# Tools

The tool directories are intentionally narrow and may be filled independently.

- `browsing`: obtain and save pages through Xochipilli's browser/session mechanism.
- `parser`: turn a saved page into the common JSON or JSONL record format.
- `merge`: call an external JSON-processing module through `merge/merge.exs`; it
  contains no filtering policy.
- `viewer`: display records according to their media and site.
