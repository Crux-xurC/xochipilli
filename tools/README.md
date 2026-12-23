# Tools

The tool directories are intentionally narrow and may be filled independently.

- `browsing`: `session.exs` (browser profiles of its own), `discover.exs` (makes URL
  handoffs), `capture.exs` (saves the HTML of one).
- `parser`: turn a saved page into the common JSON record format, by an external module
  through `parser/parser.exs`; `modules/html_index_yt` is YouTube's.
- `merge`: call an external JSON-processing module through `merge/merge.exs`; it
  contains no filtering policy.
- `viewer`: display records according to their media and site; `gophertube_list.exs`
  writes YouTube records for `gophertube --list`.
- `lib`: what the tools share: places on disk, site settings, the launcher.
