# Xochipilli

日本語の文書（下書き）: [docs/ja/](docs/ja/)

Xochipilli is a dedicated browser for social media (X, YouTube, …), built on CEF. It reads NG lists that people share and hides
the matching posts inside the browser — the "local abon" of the 2ch dedicated browsers. It never blocks anyone on the platform
itself, and never operates the site on your behalf.

**Status:** design stage; there is no code yet. The design is being worked out in Japanese in `docs/ja/`; English documents
are written once a decision is settled, and they are authoritative.

## Where things live

- this repository: code and documents only — no user data
- your own data (local rules, subscriptions, sessions): `~/.local/share/xochipilli/`, outside git
- lists you share: a separate list repository you create from a template and publish on your own GitHub account

## License

MIT (see `LICENSE`).
