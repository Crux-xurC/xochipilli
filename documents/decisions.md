# Decisions

Each decision has one home in this file. A withdrawn alternative is recorded so that
future work does not silently return to it without new evidence.

## D-language-nix-elixir — Elixir orchestration and Nix packaging

- **Status:** decided
- **Date:** 2026-12-21
- **Choice:** Use Elixir for orchestration scripts such as `merge.exs`, Rust for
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

## D-tool-boundaries — Browsing, parser, merge, and viewer are separate

- **Status:** decided
- **Date:** 2026-12-21
- **Choice:** Keep four narrow areas under `tools/`: acquisition, parsing, external
  JSON processing, and display.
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

## D-thin-merge — Conditions and policy live in external modules

- **Status:** decided
- **Date:** 2026-12-21
- **Choice:** `merge.exs` only launches an external executable and passes
  `MODULE INPUT_JSON OUTPUT_JSON [MODULE_ARGUMENT ...]`. It does not parse JSON or
  impose a common module format.
- **Reason:** An NG-user dictionary, word filter, classifier, or LLM-assisted edit is
  a user's policy. Keeping the runner as a process launcher makes it neutral and lets
  each module choose the smallest suitable implementation language and JSON shape.
- **Withdrawn alternative:** Put a built-in NG dictionary or “safe” filtering policy
  in the runner, or require every module to implement an Elixir function contract. The
  first was withdrawn because a default policy could hide records without the user's
  review; the second was withdrawn because it would make the launcher responsible for
  a data contract it does not need.
- **Revisit when:** A small standard library is requested and each policy still has an
  explicit, separately documented opt-in.

## D-rust-time-limit — The first JSON transform is Rust

- **Status:** decided
- **Date:** 2026-12-21
- **Choice:** Implement `tools/merge/modules/time_limit` as a Rust executable using
  `serde_json`. It accepts a JSON array, treats numeric `time` as elapsed minutes,
  removes records with `time >= 30`, and writes the remaining array to the requested
  output path.
- **Reason:** This is a small standalone JSON edit; Elixir is useful for firing the
  module but has little advantage inside the transformation itself. Rust also gives
  the module a clear executable boundary that can be invoked outside this repository.
- **Withdrawn alternative:** Parse and rewrite the JSON inside `merge.exs`. It was
  withdrawn because that would turn the launcher into a policy-bearing processor and
  make later external modules depend on an accidental shared format.
- **Revisit when:** Real parser output establishes a different `time` meaning, or the
  module needs conditions too complex for its current command-line contract.

## D-session-boundary — Login is a browser session, not a credential store

- **Status:** decided
- **Date:** 2026-12-22
- **Choice:** Add a future session boundary for named browser contexts. `login` lets the
  user complete login in the browser; `logout` removes Xochipilli-owned transient data
  and derived cache. Passwords, cookies, and ordinary browser profiles remain outside
  Xochipilli.
- **Reason:** The tool needs an explicit place to say which authenticated context is
  being used, but storing authentication data would expand the security responsibility
  beyond a reading and transformation tool.
- **Withdrawn alternative:** Implement a credential manager or make `logout` delete
  the user's normal Chrome profile. It was withdrawn because it would expose or destroy
  data owned by another application. Removing a dedicated Xochipilli browser profile
  may be added as a separate explicit operation.
- **Revisit when:** The browser integration requires a dedicated profile and its
  lifecycle can be documented without touching the user's ordinary profile.

## D-browsing-two-stages — Discover URLs before bounded capture

- **Status:** decided
- **Date:** 2026-12-22
- **Choice:** Split browsing into `discover` and `capture`. Site-specific discovery
  extracts candidate URLs from a search result, bookmark, or personal list; the user
  reviews or selects a candidate; capture opens that URL and saves HTML for a bounded
  period.
- **Reason:** URL syntax and result structures differ by site, while the user's choice
  of what to retrieve is an important manual boundary. It also lets discovery be
  implemented in a readable language without coupling it to browser timing.
- **Withdrawn alternative:** Have one browsing command search, choose, open, and save
  pages in one run. It was withdrawn because it would hide the selection point and mix
  site-specific URL extraction with browser/session control.
- **Revisit when:** A site cannot expose a reviewable URL candidate and a documented
  exception is required.

## D-url-handoff — Pass discovery to capture through a file

- **Status:** decided
- **Date:** 2026-12-22
- **Choice:** Discovery writes a small handoff artifact containing a site, an address,
  source information, and the adapter name. Capture consumes the selected artifact.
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
- **Choice:** Use an Elixir `parser.exs` launcher analogous to `merge.exs`. It starts a
  site-specific parser and passes input/output paths without interpreting HTML or
  enforcing one parser implementation language.
- **Reason:** Site HTML and extraction strategies differ substantially. A thin launcher
  preserves the external-module boundary already verified for merge.
- **Withdrawn alternative:** Put all site parsers in one Elixir application or make
  the launcher understand every site's HTML. Both were withdrawn because they would
  turn orchestration into a site-policy and selector maintenance layer.
- **Revisit when:** Shared parsing primitives become demonstrably useful without
  coupling site-specific adapters.

## D-capture-runtime-deferred — Capture language follows browser integration

- **Status:** deferred
- **Date:** 2026-12-22
- **Choice:** Do not choose Rust, Python, or Elixir for bounded HTML capture yet. First
  select the browser connection mechanism and define its session/security boundary.
- **Reason:** Capture is dominated by browser control, login state, timing, and cleanup;
  language choice made before that mechanism would be speculative.
- **Withdrawn alternative:** Declare Python or Rust immediately because it is already
  used elsewhere. It was withdrawn because an existing language does not determine
  whether the required browser connection is available or safe.
- **Revisit when:** A concrete external browser or embedded-browser interface has been
  tested with a synthetic page and a bounded timeout.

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
