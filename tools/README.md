# Tools

The tool directories are intentionally narrow and may be filled independently.

- `browsing`: `search.exs` (a site's search in one step), `session.exs` (browser profiles of
  its own), `discover.exs` (makes URL handoffs), `capture.exs` (saves the HTML of one),
  `clean.exs` (removes what searches and captures left).
- `parser`: turn a saved page into the common JSON record format, by an external module
  through `parser/parser.exs`; `modules/html_index_yt` is YouTube's.
- `nd_tools`: narrow records down, JSON to JSON of the same shape, by an external
  program through `nd_tools/nd.exs`; the launcher contains no filtering policy.
- `viewer`: `modules/view` lists records with pictures, plays, and opens in the browser;
  `open.exs` opens one record in the user's ordinary browser.
- `guide.sh`: asks for each step of a search and runs the tools above with the answers.
- `lib`: what the tools share: places on disk, site settings, the launcher.
