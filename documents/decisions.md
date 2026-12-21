# Decisions

Each decision has one home in this file. A withdrawn alternative is recorded so that
future work does not silently return to it without new evidence.

## D-language-nix-elixir — Elixir scripts packaged by Nix

- **Status:** decided
- **Date:** 2026-12-21
- **Choice:** Use Elixir for the CLI programs and Nix flakes for the runtime and
  package boundary. The initial tools may be scripts and do not require a Mix project.
- **Reason:** This matches the user's Nix-managed environment and the conventions of
  the surrounding projects, while keeping the first implementation small.
- **Withdrawn alternative:** Make Mix the primary project boundary. It was withdrawn
  because it would add a second dependency/workflow boundary before dependencies or
  application supervision require one.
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
- **Choice:** The merge runner only loads a module, passes JSON plus conditions, and
  writes the returned JSON. The initial contract is
  `process(data, conditions) -> {:ok, data} | {:error, reason}`.
- **Reason:** An NG-user dictionary, word filter, classifier, or LLM-assisted edit is
  a user's policy. Keeping it external makes the runner neutral and makes the policy
  inspectable, replaceable, and separately testable.
- **Withdrawn alternative:** Put a built-in NG dictionary or “safe” filtering policy
  in the runner. It was withdrawn because a default policy could hide records without
  the user's review and would be mistaken for a project recommendation.
- **Revisit when:** A small standard library is requested and each policy still has an
  explicit, separately documented opt-in.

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
