# Xochipilli

Xochipilli is a small, local toolset for reading social-media pages through a browser,
turning saved pages into structured JSON, applying user-supplied processors, and viewing
the result in terminal tools. The first targets are X, YouTube, and Pinterest.

The repository is intentionally split into tools with narrow responsibilities:

- `tools/browsing`: browser-side acquisition and saved-page artifacts
- `tools/parser`: `html_index_yt`, `html_index_xt`, `html_index_pt`, and other page parsers
- `tools/merge`: a thin Elixir runner for external JSON-processing modules
- `tools/viewer`: site- and media-specific terminal viewers
- `workflows`: manual work descriptions for [witness](https://github.com/Crux-xurC/witness)

The tools are meant to be used from a Nix development shell. The workflow files are
deliberately instructions for a person, not an unattended automation system: witness
records where the person is and what should be considered next.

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

## Status

The repository is being prepared as an Elixir/Nix toolset. The previous Japanese design
draft and task list are kept under [`old/docs/ja/`](old/docs/ja/) while the new tool
boundaries are settled.

## Data and privacy

This repository contains code, examples, and workflow descriptions only. Do not commit
saved pages, cookies, browser profiles, private conditions, or real posts. Keep personal
data outside Git, for example under `~/.local/share/xochipilli/`.

## License

MIT (see `LICENSE`).
