# Xochipilli

Xochipilli is a small, local toolset for reading social media in the terminal. It searches a
site, turns the results into JSON, narrows them down by programs and lists of the user's own,
and only then shows them with their pictures. The first targets are YouTube, X, and Pinterest.

YouTube works from the search to playing. X and Pinterest have their addresses and capture, and
no parser yet; [`documents/scope.md`](documents/scope.md) says what works.

## Install

Needed:

- Linux on x86_64, and [Nix](https://nixos.org/download/) with flakes enabled
  (`experimental-features = nix-command flakes` in `~/.config/nix/nix.conf`)
- mpv, from your distribution, to play videos
- a default browser that `xdg-open` knows, to open pages
- Chromium or Chrome, only for `capture`

Nix brings the rest (fzf, chafa, curl, yt-dlp, Elixir). To try it without installing:

```text
nix run github:Crux-xurC/xochipilli
```

To install, update, and remove it:

```text
nix profile install github:Crux-xurC/xochipilli
nix profile upgrade xochipilli
nix profile remove xochipilli
```

Removing it leaves your files; `xochipilli clean` removes what searches left, and the rest is in
`~/.config/xochipilli` and `~/.local/share/xochipilli`.

## Use

`xochipilli` alone asks for each step. Enter takes what is in brackets, and Ctrl-D leaves.

```text
$ xochipilli
site [1]:  (1) YouTube > 1
maximum number of items, 1-100 [20] > 50
search terms > aurora timelapse
narrow down (Enter: go on):  (1) ng-name  (2) ng-word  (3) time-limit > 3
remove videos of this many minutes or longer [30] > 20
narrow down (Enter: go on):  (1) ng-name  (2) ng-word  (3) time-limit >
view it? (1) Y: view  (2) n: no, quit  [Y] >
```

In the list:

| Key | |
|---|---|
| Enter | plays a video; opens the page, for a site that cannot be played |
| Ctrl-O | opens the page in your ordinary browser, where you can like or save it yourself |
| typing | searches in the list |
| Esc | leaves |

Each step is also a command, and every result is a file to look at:

```text
xochipilli search --max 50 yt aurora timelapse > index.json
xochipilli nd time-limit index.json short.json 20
xochipilli view short.json
xochipilli clean                     # removes what searches left, after asking
xochipilli help                      # all the commands
```

### Your own lists

`ng-name` removes authors and `ng-word` removes words that are in a list of yours. An entry can
have a reason, which is shown with everything it removes:

```text
xochipilli nd --add ng-word-list reaction "only the originals"
xochipilli nd --add ng-name-list "Some Channel" "misleading thumbnails"
```

The lists are `~/.config/xochipilli/nd/lists/*.json`, for you to edit. You can also
[write a program of your own, and share it](documents/nd-programs.md).

### When a video does not play

YouTube changes, and an older yt-dlp is then refused (`HTTP error 403`). Update Xochipilli, or, if
that is not enough, run it with the newest yt-dlp in nixpkgs:

```text
nix run github:Crux-xurC/xochipilli --override-input nixpkgs-fresh github:NixOS/nixpkgs/nixos-unstable
```

## Where things are

- `sites`: what is particular to a site: its addresses and the limits of a capture
- `tools/browsing`: searches in one step, sessions, URL discovery, and saved pages
- `tools/parser`: programs that turn a site's page into records (`html_index_yt`)
- `tools/nd_tools`: narrowing down; [how to write and share a program](documents/nd-programs.md)
- `tools/viewer`: a terminal list with pictures, for the records of any site
- `workflows`: manual work descriptions for [witness](https://github.com/Crux-xurC/witness):
  instructions for a person, not automation

The design record is kept under [`documents/`](documents/). Read [`documents/scope.md`](documents/scope.md)
before adding a tool, and record a choice and the withdrawn alternatives in
[`documents/decisions.md`](documents/decisions.md).

## Why this exists

This started from the frustration that, after blocking someone, it is often unclear
who was blocked and why. It is a local reading and organizing aid, not a replacement
for a platform's moderation controls.

The project does not aim to perform platform actions such as blocking, posting,
following, liking, or messaging on the user's behalf. It provides tools for acquiring,
transforming, filtering, and displaying data; the user decides what to run and how to
use the result.

Sharing block lists or filtering rules is technically possible, but is not recommended
without checking their source, contents, and consequences. This project provides tools
and examples only. Operation of the tools, the rules applied, and the resulting data
remain the user's responsibility.

## Development

```text
git clone https://github.com/Crux-xurC/xochipilli
cd xochipilli
nix develop
bin/xochipilli
```

`nix flake update nixpkgs-fresh` moves yt-dlp alone.

Tests, on synthetic pages only: `nix develop -c elixir test/tools_test.exs`, and
`nix flake check` for all but capture, which needs a browser.

An earlier Japanese design, for a dedicated CEF browser, is withdrawn and kept under
[`old/docs/ja/`](old/docs/ja/) as history (`D-terminal-tools-over-cef`).

## Data and privacy

This repository contains code, examples, and workflow descriptions only. Do not commit
saved pages, cookies, browser profiles, reference lists of your own, or real posts.
[`documents/protocol.md`](documents/protocol.md) says where each is kept outside Git.

## License

MIT (see `LICENSE`).
