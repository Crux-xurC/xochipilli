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
- Search a site in one step where one plain request gives the results (`search`): the
  user's words in, records out. Without a login, and with no more
  requests than the number of items asked for needs (100 items at most).
- Ask for each step of a search (`guide`). The user answers every step; none follows by itself.
- Let a user acquire a page through a browser/session they control and preserve a
  temporary HTML artifact. The saved artifact gives later parsing a stable input and
  keeps authentication and browser state outside the repository.
- Convert site-specific saved pages into a common JSON representation, with
  site names such as `yt` (YouTube), `xt` (X), and `pt` (Pinterest). A common shape is
  what allows viewers and processors to be shared across sites.
- Narrow records down between parser and viewer by `nd` steps, each JSON to JSON of the same
  shape: none, one, or several. `nd` only starts the module the user names; filtering
  policy belongs to the module and its conditions, not to the launcher.
- Provide viewers that primarily read generated data. Opening a link, opening an
  image in a new tab, and saving a file remain explicit user actions.
- Hand the address of one chosen record to the user's ordinary browser (`open`). Liking,
  saving, replying, following, and blocking are done there, by the user, on the site's
  own page. This assumes that the user is logged in to each site in that browser:
  Xochipilli neither checks nor arranges it, and its own sessions are for `capture` only.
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
- No collection of passwords or cookies, and no reading or driving of the user's
  ordinary browser profile or the logins in it. `open` only gives that browser an address.
- No blocking, posting, following, liking, messaging, or other platform action on the
  user's behalf. This is a reading, organizing, and transformation toolset. `open` opens
  a page and does nothing in it.
- No record of what the user did in the ordinary browser. A like given there does not
  show in the records, not even after another capture: no parser reads it.
- No promise that a platform's HTML, selectors, rate limits, or terms remain stable.
  Site adapters must be expected to need maintenance.
- No built-in endorsement of an NG dictionary, shared block list, classifier, or LLM
  judgement. A block list can be shared technically, but this project does not
  recommend sharing or adopting one without checking its source and consequences.
- No promise that an LLM, external `nd` module, or generated condition file is
  correct. The user remains responsible for review of both conditions and output.
- No real saved pages, posts, credentials, private conditions, or browser artifacts in
  Git. Personal data stays in a user-selected local data directory.

## Works now

- `session`, `discover`, and `capture` for all three sites, by their settings in `sites/`.
  Capture was tried on YouTube without a login (2026-12-24); X and Pinterest have not
  been tried, and their selectors are unconfirmed.
- `html_index_yt`, for pages that list videos and for a video's own page.
- `search` for YouTube, up to 100 items; `guide`, and `clean` for what they leave.
- `nd` with `time-limit` (length of videos), `ng-name`, and `ng-word`.
- `view`, for the records of any site: pictures, playing (YouTube), opening in the browser.
- `open`, for a record of any of the three sites.

## Planned, not yet promised

- `html_index_xt` and `html_index_pt` parser entry points, to be written against pages
  the user has captured and kept outside Git.
- `search` for X and Pinterest, if one request turns out to give their results.
- Viewers of another kind, such as a grid of Pinterest's pictures, if `view` is not enough.
- A filter by the time since posting. Lists give only words such as “3 days ago”.

## Reconsideration triggers

Revisit this scope when an implementation needs browser credentials, unattended
platform actions, a new data owner, a live-network dependency in tests, or a policy
that should be shared rather than user-supplied. Such a change requires a new decision record before
code is expanded.
