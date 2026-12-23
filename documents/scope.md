# Scope

This document defines the initial boundary of Xochipilli before the individual tools
are implemented. “Promised” describes the responsibility of this repository; “outside
the promises” describes things a user must not infer from its existence; “planned” is
work that may be added without being a guarantee.

## Promised

- Provide a Nix-managed Elixir toolset with small command-line entry points. This
  matches the surrounding projects and keeps the runtime reproducible without making
  Mix the required user-facing workflow.
- Treat login as a user-controlled browser session boundary, not as a credential
  manager. A session is a browser profile made for Xochipilli and filled by the browser;
  the tools do not read or export the passwords and cookies in it, and leave the user's
  ordinary profile alone.
- Separate browsing into URL discovery and bounded HTML capture. Discovery makes
  addresses and opens no page; capture opens one the user chose, always within a time
  limit, and writes an HTML artifact. Separating them preserves the user's review point.
- Let a user acquire a page through a browser/session they control and preserve a
  temporary HTML artifact. The saved artifact gives later parsing a stable input and
  keeps authentication and browser state outside the repository.
- Convert site-specific saved pages into a common JSON or JSONL representation, with
  site names such as `yt` (YouTube), `xt` (X), and `pt` (Pinterest). A common shape is
  what allows viewers and processors to be shared across sites.
- Keep `merge` thin: load a user-supplied processor, pass it JSON and conditions, and
  write the named result. Filtering policy belongs to the external module, not to
  this runner.
- Provide viewers that primarily read generated data. Opening a link, opening an
  image in a new tab, and saving a file remain explicit user actions.
- Provide witness workflow files as readable work instructions. They reduce hesitation
  and preserve the next step, while the user decides whether and when to execute it.

## Outside the promises

- No unattended browser operation, automatic refresh loop, or automatic transition
  between workflow steps. A refresh script may be offered, but running it is still a
  user's decision.
- No assumption that `logout` can safely remove a user's ordinary browser profile.
  The default logout scope is Xochipilli's own transient state and derived cache;
  browser-profile removal requires a separate, explicit operation for a dedicated
  profile.
- No collection of passwords or cookies, and no use of the user's ordinary browser
  profile or the logins in it.
- No blocking, posting, following, liking, messaging, or other platform action on the
  user's behalf. This is a reading, organizing, and transformation toolset.
- No promise that a platform's HTML, selectors, rate limits, or terms remain stable.
  Site adapters must be expected to need maintenance.
- No built-in endorsement of an NG dictionary, shared block list, classifier, or LLM
  judgement. A block list can be shared technically, but this project does not
  recommend sharing or adopting one without checking its source and consequences.
- No promise that an LLM, external merge module, or generated condition file is
  correct. The user remains responsible for review of both conditions and output.
- No real saved pages, posts, credentials, private conditions, or browser artifacts in
  Git. Personal data stays in a user-selected local data directory.

## Works now

- `session`, `discover`, and `capture` for all three sites, by their settings in `sites/`.
  Capture was tried on YouTube without a login (2026-12-24); X and Pinterest have not
  been tried, and their selectors are unconfirmed.
- `html_index_yt`, for pages that list videos and for a video's own page.
- `merge` with the example `time-limit`; `viewer` for `gophertube --list`.

## Planned, not yet promised

- `html_index_xt` and `html_index_pt` parser entry points, to be written against pages
  the user has captured and kept outside Git.
- X text-oriented and Pinterest thumbnail-oriented viewers that can hand an explicit
  link or save action to the user's browser or desktop tools.
- `time-limit` reads a numeric `time`, which `xochipilli.index.v1` does not have; what it
  should read is open.

## Reconsideration triggers

Revisit this scope when an implementation needs browser credentials, unattended
platform actions, a new data owner, a live-network dependency in tests, or a policy
that should be shared rather than user-supplied. Such a change requires a new decision record before
code is expanded.
