# Contributing

Bartenders Deal is a native iPhone app: SwiftUI, iOS 26 minimum, Swift 6 with strict concurrency.

- **Start here:** [AGENTS.md](AGENTS.md) covers the repo layout, the dev loop (`scripts/run`,
  `scripts/shot`, `scripts/test`, `scripts/check`), routes and snapshots, recipe data, sharing and
  the issue workflow. It applies to people and coding agents alike.
- **Board:** https://github.com/users/hugodelahousse/projects/1
- **Share service:** [web/share-worker](web/share-worker/README.md), the Cloudflare Worker behind
  share links.

## Quick start

```sh
scripts/run              # build, install and launch on this worktree's simulator
scripts/shot --list      # every screen you can capture
scripts/shot detail/iba.negroni
scripts/check            # lint + all tests; run before pushing (there is no CI)
```

## Design docs

- [Art direction](docs/art-direction/README.md): the four directions; the app uses **C · Low Light**.
- [Illustration style](docs/illustration-style.md): the painterly-dimensional style for all
  illustrations (cocktails, bar interiors, characters), with prompts, a moodboard and a review
  checklist.
- [App Store copy](docs/store/app-store.md): subtitle, promo text and description.

## README images

The hero banner and framed screenshots in `docs/readme/` come from `scripts/shot` captures. To
refresh them, capture the routes listed in [docs/readme/make-images.sh](docs/readme/make-images.sh)
into a folder and run `docs/readme/make-images.sh <folder>`.
