# Decisions

Each decision has one home in this file. A withdrawn alternative is recorded so that
future work does not silently return to it without new evidence.

## D-terminal-tools-over-cef — Terminal tools replace the dedicated CEF browser

- **Status:** decided
- **Date:** 2026-12-21 (reason recorded 2026-12-24)
- **Choice:** Build Xochipilli as small command-line tools and terminal viewers, not as
  a browser of its own.
- **Reason:** Work on a fork of [GopherTube](https://github.com/Crux-xurC/gophertube),
  a terminal YouTube client, showed how much a TUI can already do: search, list,
  preview thumbnails, and hand playback to mpv. If that is enough for YouTube, the same
  approach should reach other sites without building and maintaining a browser.
- **Withdrawn alternative:** A dedicated browser on CEF, based on poca (C++20), with
  TypeScript adapters and a judging core injected into each page to hide posts in place.
  This is the design in [`old/docs/ja/design-memo.md`](../old/docs/ja/design-memo.md).
  It is withdrawn, not paused: its milestones and `old/docs/ja/tasks.md` are history,
  not a plan. What is given up with it is hiding posts inside the site's own page;
  filtering now applies to the extracted data shown in a viewer.
- **See also:** `D-capture-devtools-pipe`, how `capture` uses an installed browser.
- **Revisit when:** A needed site cannot be read usefully outside its own page, or
  hiding posts in place becomes a requirement.

## D-language-nix-elixir — Elixir orchestration and Nix packaging

- **Status:** decided
- **Date:** 2026-12-21
- **Choice:** Use Elixir for orchestration scripts such as `nd.exs`, Rust for
  self-contained JSON transformations when appropriate, and Nix for the runtime and
  package boundary. The initial tools do not require a Mix project.
- **Reason:** This matches the user's Nix-managed environment and keeps orchestration
  and data transformation independently replaceable.
- **Withdrawn alternative:** Make Mix the primary project boundary or implement every
  JSON transformation in Elixir. These were withdrawn because they would add a second
  dependency/workflow boundary and make Elixir a requirement even where a standalone
  Rust JSON tool is clearer.
- **Revisit when:** Dependency management, tests, or supervision become materially
  harder to maintain as scripts.

## D-manual-witness — Witness records work; the user executes it

- **Status:** decided
- **Date:** 2026-12-21
- **Choice:** Keep witness targets as procedure-like work descriptions. A target may
  have no command and may pause for a refresh, review, or user decision.
- **Reason:** The purpose is to remove hesitation and preserve context without taking
  control away from the person operating a logged-in browser.
- **Withdrawn alternative:** Make witness an automation engine that advances steps,
  refreshes pages, or runs the full pipeline unattended. It was withdrawn because it
  would blur consent and authentication boundaries and make an LLM or stale workflow
  appear more authoritative than the user.
- **Revisit when:** A clearly bounded, opt-in action can be added without changing
  witness's manual-work contract.

## D-tool-boundaries — Browsing, parser, nd_tools, and viewer are separate

- **Status:** decided
- **Date:** 2026-12-21
- **Choice:** Keep four narrow areas under `tools/`: acquisition, parsing, narrowing
  down (JSON to JSON), and display.
- **Reason:** Each boundary has a different failure mode and data sensitivity. Saved
  HTML can be inspected independently, parsing can be fixture-tested, policies can be
  swapped as external modules, and viewers can remain read-oriented.
- **Withdrawn alternative:** Build one site-specific application containing browser
  control, selectors, filtering policy, and TUI rendering. It was withdrawn because
  changes to one concern would force changes to all the others and make policy harder
  to inspect or replace.
- **Revisit when:** A boundary creates more coupling than it removes, with evidence
  recorded in a new decision.

## D-snapshot-input — Saved HTML is the parser's normal input

- **Status:** decided
- **Date:** 2026-12-21
- **Choice:** Browsing produces a temporary snapshot; parsers consume that snapshot.
  Live acquisition and parsing are not required to happen in one process.
- **Reason:** The snapshot is reviewable, repeatable, and keeps browser session state
  out of the parser. It also supports the deliberate content cutoff in the workflow.
- **Withdrawn alternative:** Have each parser fetch a URL directly. It was withdrawn
  as the default because network timing, login state, and page mutations would make a
  parser result harder to reproduce and harder to test.
- **Revisit when:** A site cannot expose the needed content through a saved artifact
  and a narrowly scoped live adapter can preserve the same review boundary.

## D-nd-tools — Narrowing down is JSON to JSON of the same shape

- **Status:** decided; replaces `D-thin-merge` (2026-12-21)
- **Date:** 2026-12-31
- **Choice:** What happens between parser and viewer is gathered in `tools/nd_tools`
  (narrow down) and run as `nd MODULE INPUT_JSON OUTPUT_JSON [MODULE_ARGUMENT ...]`. A
  module reads an array of `xochipilli.index.v1` records and writes one. `nd.exs` still
  only starts an external executable; conditions and policy live in the module.
- **Reason:** With one shape on both sides, steps can be chained, reordered, or left out,
  and viewers need not know whether there were any. An NG-user dictionary, a word filter, a
  classifier, or an LLM-assisted edit is a user's policy: a launcher that holds none is
  neutral, and each module chooses its language.
- **Withdrawn alternative:** The name `merge`, which says that inputs are joined; nothing
  was. Leaving the JSON shape to each module (`D-thin-merge`): a module could then end the
  path, as the first `time-limit` did by reading a field no parser writes. A command that
  runs a whole chain: the results between the steps are there to be looked at. A built-in NG
  dictionary or “safe” policy in the launcher: it could hide records without the user's
  review. An Elixir function contract for modules: it would fix their language.
- **Revisit when:** A step needs more than one input, or chains grow too long to run by
  hand.

## D-rust-time-limit — The first JSON transform is Rust, and filters by length

- **Status:** decided
- **Date:** 2026-12-21, amended 2026-12-31
- **Choice:** Implement `tools/nd_tools/modules/time_limit` as a Rust executable using
  `serde_json`. It accepts an array of `xochipilli.index.v1` records, reads the length of
  a video from `duration_text`, removes those of the limit or longer (30 minutes unless
  given), and writes the rest. A record without a readable length is kept and counted on
  stderr.
- **Reason:** This is a small standalone JSON edit; Elixir is useful for firing the
  module but has little advantage inside the transformation itself. The length is what
  YouTube's pages give exactly. Keeping what has no length hides nothing for a reason the
  user did not state.
- **Withdrawn alternative:** Parse and rewrite the JSON inside the launcher: it would turn
  it into a policy-bearing processor. A numeric `time` of elapsed minutes (this
  decision until 2026-12-31): it was a placeholder that no parser writes. The time since
  posting: a list gives it only as words such as “3 days ago”, in the page's language.
- **Revisit when:** Another site's records have a length in another form, or the module
  needs conditions too complex for its current command-line contract.

## D-session-boundary — Login is a browser session, not a credential store

- **Status:** decided
- **Date:** 2026-12-22
- **Choice:** A session is a named browser profile made for Xochipilli
  (`~/.local/share/xochipilli/profiles/<site>/<name>`). `login` opens it in an ordinary
  browser window for the user to log in; `logout` removes the site's captures from the
  cache; `forget` removes the profile. Xochipilli's code does not read, copy, or export
  the passwords and cookies the browser keeps there, and does not touch the user's
  ordinary profile.
- **Reason:** The tool needs an explicit place to say which authenticated context is
  being used, but storing authentication data would expand the security responsibility
  beyond a reading and transformation tool.
- **Withdrawn alternative:** Implement a credential manager or make `logout` delete
  the user's normal Chrome profile. It was withdrawn because it would expose or destroy
  data owned by another application.
- **Revisit when:** A site refuses to log in from a profile of its own.

## D-browsing-two-stages — Discover makes addresses, capture opens one

- **Status:** decided
- **Date:** 2026-12-22, amended 2026-12-24
- **Choice:** `discover` makes addresses and opens no page: a search's address from
  words, or the addresses of a list, of the command line, or of records chosen from a
  parser's output. `capture` opens one of them and saves its HTML within limits. A
  search therefore goes round twice: search address → capture → parser → candidates,
  then chosen candidate → capture → parser.
- **Reason:** The candidates of a search are on a page that has to be captured and
  parsed like any other. With that left to the same two tools, discovery needs no
  browser, no login, and no knowledge of a site's HTML, and is tested without them.
  The user's choice stays between the rounds.
- **Withdrawn alternative:** Discovery that extracts candidates from a search result
  itself (this decision until 2026-12-24): it would have held a second copy of capture
  and parser. Also one command that searches, chooses, opens, and saves in one run: it
  would hide the selection point.
- **Revisit when:** A site's candidates cannot be had from a captured page.

## D-search-one-step — A search is a site's operation: words in, records out

- **Status:** decided; amends `D-browsing-two-stages` and `D-capture-devtools-pipe`
- **Date:** 2027-01-01
- **Choice:** `search SITE WORD...` fills the site's search address, makes one plain HTTP
  request, runs the site's parser, and gives the records on stdout. With `--max N` (1 to 100)
  it asks for the next results as the site's page does when scrolled, half a second apart, until
  there are N; how to ask is the parser's to know (`--next`). The page and the records
  are also kept under the captures. It works for the sites whose settings name a
  `search_parser`: YouTube now. No picture is loaded; `view` does that, after `nd`.
- **Reason:** The form of a search address is fixed and was in `sites/` already, and
  YouTube's answer holds its records as JSON without a browser running it. Three commands,
  three files, and a browser window were a long way to one list. The user's choice is not
  taken away: it is made on the records.
- **Withdrawn alternative:** Taking the search of the GopherTube fork: it drops the
  channel's id, and the narrowing down would have to be fitted into it. Driving Chromium
  out of sight for every site: a logged-in account that is searched by a program may be
  suspended, and YouTube does not need it.
- **Revisit when:** YouTube stops answering a plain request, or another site's search can be
  had by one.

## D-guide — Questions for the usual way, and each step still on its own

- **Status:** decided
- **Date:** 2027-01-01
- **Choice:** `xochipilli` with nothing after it (or `guide`) asks for the site, the number
  of items, the words, what to narrow down by, and whether to view, and runs `search`, `nd`
  and `view` with the answers. It is a shell script, does nothing those do not, and keeps its
  files with the search's page. `clean` removes what searches and captures left.
- **Reason:** Typing file names from step to step was most of the work. Every step still waits
  for the user's answer, the file of every step is kept, and `view` needs a parent that leaves it
  the terminal, which a shell does.
- **Withdrawn alternative:** One command with all the answers as options: it would be a second
  interface beside the tools. Removing the files when the guide ends: what a step removed
  could not be looked up, nor the list seen again.
- **Revisit when:** The guide needs something the tools cannot do by themselves.

## D-nd-catalog — Programs are found in a catalog, and refer to lists

- **Status:** decided
- **Date:** 2027-01-01
- **Choice:** Three things know nothing of each other: a program, which turns JSON into JSON
  by its arguments; a catalog file, which names a program and the argument it wants; and a
  reference list, the user's JSON of `match` and `reason`. The guide shows what the catalog
  directories and `sites/` hold and has no name of a program or a site in it.
- **Reason:** A program or a site is added by adding a file, and a list can be shared by
  programs, made by another tool, or changed without touching one. The project began with not
  knowing who was blocked and why, so an entry has a place for the reason, and every record
  removed is told with it.
- **Withdrawn alternative:** The menu written out in the guide: it has to be changed with every
  program. Asking each program to describe itself: a program from elsewhere would need to
  know Xochipilli. Text files of conditions, tried first: easier to type, which `nd --add` makes
  up for, but a second format beside JSON. Skipping a malformed entry: what the user meant to
  remove would come through unseen.
- **Revisit when:** A program wants an argument that is neither a list nor a number.

## D-view —## D-view — One list for every site, made of fzf, chafa, curl and mpv

- **Status:** decided; replaces the handing over to `gophertube --list`
- **Date:** 2027-01-01
- **Choice:** `view INDEX_JSON` (`tools/viewer/modules/view`, Rust) lists records with the
  picture of the one under the cursor. Enter plays it with mpv where the site's settings have
  `play` (the options for mpv), and opens it in the ordinary browser elsewhere; Ctrl-O always
  opens the browser. A picture is fetched when its record is looked at, into a directory
  that is removed at the end.
- **Reason:** An address, a text, and a picture are common fields, so one viewer serves every
  site and reads the records as they are. Pictures come after `nd`: nothing is fetched for
  what was narrowed out.
- **Withdrawn alternative:** GopherTube as the viewer: it is for YouTube only and needed a
  conversion. Its code is GPL-3 and this repository MIT, so `view` was written anew. An
  Elixir script: a program it starts does not have the terminal, and the preview would start
  a VM at every move of the cursor. For the first reason `bin/xochipilli` starts `view` itself.
- **Revisit when:** A site needs a list of another kind, such as Pinterest's grid.

## D-fresh-yt-dlp — yt-dlp comes from a newer nixpkgs than the rest

- **Status:** decided
- **Date:** 2027-01-01
- **Choice:** A second input, `nixpkgs-fresh`, gives yt-dlp and nothing else. It is moved by
  `nix flake update nixpkgs-fresh` when playing breaks.
- **Reason:** The pinned nixpkgs, kept the same as the surrounding projects for Elixir, had
  yt-dlp 2026.03.17, with which mpv was refused (403) for two videos of three; 2026.12.12
  played all three. yt-dlp has to follow YouTube; the rest does not.
- **Withdrawn alternative:** Moving the one nixpkgs: Elixir and OTP would part from the other
  projects at every repair of playing. The system's yt-dlp: it may not be there.
- **Revisit when:** Something else has to follow a site as closely.

## D-site-settings — One file a site, with the user's own laid over it

- **Status:** decided
- **Date:** 2026-12-24
- **Choice:** `sites/<site>.json` holds what is public about a site: its hosts, the
  form of its search address, the forms of an item's address, the selector that counts
  items, and the default limits of a capture. A file of the same name under
  `~/.config/xochipilli/sites/` is laid over it, for the session to use and for limits
  of one's own. How a page's HTML becomes records is not there; that is the parser's.
- **Reason:** These change at different times and for different people. Addresses
  rarely change, a site's HTML often does, and which session to use is nobody else's
  business.
- **Withdrawn alternative:** One settings file holding all of it, or a program per site
  for addresses. The first would mix private choices into Git; the second is more than
  a pattern and a template need.
- **Revisit when:** A site's addresses cannot be made by a template.

## D-capture-limits — A capture ends at the first limit reached

- **Status:** decided
- **Date:** 2026-12-24
- **Choice:** Limits on seconds, items, and scrolls; the first one reached ends the
  capture, and it also ends when the page has settled. The time limit always applies
  and is at most ten minutes. No site scrolls by default (`max_scrolls` is 0); with
  `--manual` the user scrolls and ends it with Enter.
- **Reason:** There is no page long enough to run on without end. Scripted scrolling in
  a logged-in account is automation, which X in particular forbids and may suspend an
  account for, so it is something a user turns on, not a default.
- **Withdrawn alternative:** Scroll until nothing new appears. Such pages have no end.
- **Revisit when:** A site shows nothing useful without scrolling.

## D-url-handoff — Pass discovery to capture through a file

- **Status:** decided
- **Date:** 2026-12-22
- **Choice:** Discovery writes a small handoff artifact containing a site, an address,
  source information, and the adapter name, one JSON object a line. Capture consumes one
  line of it; when there are more, the user says which.
  The first envelope is `xochipilli.url-handoff.v1`; site-specific fields remain
  adapter-owned.
- **Reason:** A file preserves the intermediate result for review, editing, witness,
  and later reproduction. It also avoids pretending that all sites share the same URL
  semantics.
- **Withdrawn alternative:** Pipe discovery directly into capture or require one
  repository-wide URL record with every possible site field. The first was withdrawn
  because it removes the user's review point; the second because it would freeze
  unrelated site details into a common contract.
- **Revisit when:** A viewer or workflow needs a richer handoff, in which case the
  envelope version and compatibility rules must be recorded first.

## D-parser-launcher — Parser orchestration stays thin

- **Status:** decided
- **Date:** 2026-12-22
- **Choice:** Use an Elixir `parser.exs` launcher analogous to `nd.exs`. It starts a
  site-specific parser and passes input/output paths without interpreting HTML or
  enforcing one parser implementation language.
- **Reason:** Site HTML and extraction strategies differ substantially. A thin launcher
  preserves the external-module boundary already verified for `nd` (then `merge`).
- **Withdrawn alternative:** Put all site parsers in one Elixir application or make
  the launcher understand every site's HTML. Both were withdrawn because they would
  turn orchestration into a site-policy and selector maintenance layer.
- **Revisit when:** Shared parsing primitives become demonstrably useful without
  coupling site-specific adapters.

## D-capture-devtools-pipe — Capture starts the user's browser and speaks over a pipe

- **Status:** decided; replaces `D-capture-runtime-deferred` (2026-12-22)
- **Date:** 2026-12-24
- **Choice:** `capture.exs` starts the installed Chromium or Chrome with a profile of
  Xochipilli's own and speaks the DevTools protocol over `--remote-debugging-pipe`. It
  is written in Elixir. Without a session the profile is temporary and is removed
  afterwards. The browser comes from the system (`XOCHIPILLI_BROWSER` chooses one), not
  from Nix.
- **Reason:** The deferral asked for a mechanism tested on a synthetic page with a time
  limit; `test/tools_test.exs` is that test. A pipe opens no port through which another
  program could drive a logged-in browser, and needs no library: Elixir has JSON and
  ports.
- **Withdrawn alternative:** `--remote-debugging-port`, which needs a WebSocket client
  and is open to every program of the machine; Playwright or Selenium, a large
  dependency for five commands; CEF, a browser to build and keep updated
  (`D-terminal-tools-over-cef`); the user's ordinary profile, which is not
  Xochipilli's to drive.
- **Revisit when:** Chromium drops the pipe, or a site needs another browser.

## D-open-in-browser — Reactions are made in the user's ordinary browser

- **Status:** decided
- **Date:** 2026-12-31
- **Choice:** `open INDEX_JSON ID` gives the address of one record to `xdg-open`
  (`XOCHIPILLI_OPENER` chooses another program). Likes and every other reaction are the
  user's, on the site's own page. Only addresses of the hosts in `sites/` are opened, and
  one at a time. The user is assumed to be logged in to the site in that browser.
- **Reason:** Xochipilli searches and reads; a reaction needs only the page. A link needs
  no API, credentials, or selectors for buttons, and works for every site, since `url` is a
  common field. The ordinary browser already has the logins, and the account that reacts
  can be another than the one that captures.
- **Withdrawn alternative:** Pressing the site's buttons through DevTools or an API: it is
  a platform action on the user's behalf, which the scope excludes. Opening the page in a
  session's profile: that profile is for `capture` and is used by one browser at a time.
  Opening several records at once: it comes close to automation.
- **Revisit when:** A site's item cannot be opened by its address, or the state of a
  reaction is wanted in the records.

## D-index-names — Site suffixes are short and uniform

- **Status:** decided
- **Date:** 2026-12-21
- **Choice:** Use `html_index_yt`, `html_index_xt`, and `html_index_pt` for the first
  parser family, with site metadata in the output rather than separate output shapes.
- **Reason:** The names are compact for CLI use and make the supported site visible
  without hiding the common parser purpose.
- **Withdrawn alternative:** Keep `html_list_yt` as the general name or invent a
  different naming scheme per site. `html_list_yt` was withdrawn because “list” is a
  playlist-specific concept here, and per-site names would make shared tooling less
  obvious.
- **Revisit when:** A site needs a genuinely different artifact or output contract;
  that exception must be documented instead of encoded as an unexplained suffix.

## D-private-operation — Personal data stays outside Git

- **Status:** decided
- **Date:** 2026-12-21
- **Choice:** Keep saved pages, browser profiles, cookies, private conditions, and
  real posts in a user-selected local data directory. Repository fixtures are synthetic.
- **Reason:** The tool handles logged-in browser output and potentially sensitive
  filtering decisions. Separating operation data from source code reduces accidental
  publication and keeps examples auditable.
- **Withdrawn alternative:** Commit realistic captures and shared block lists as
  convenient examples. It was withdrawn because convenience does not justify exposing
  personal data or implying that a shared list is correct.
- **Revisit when:** A redacted, synthetic, or consented fixture format can demonstrate
  a behavior without becoming an operational data store.
