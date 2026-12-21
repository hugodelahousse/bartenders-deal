# Contributing

Bartenders Deal is a native iPhone app: SwiftUI, iOS 26 minimum, Swift 6 with strict concurrency.

- **Start here:** [AGENTS.md](AGENTS.md) covers the repo layout, the dev loop (`scripts/peek`,
  `scripts/run`, `scripts/shot`, `scripts/test`, `scripts/check`), routes and snapshots, recipe data, sharing and
  the issue workflow. It applies to people and coding agents alike.
- **Board:** https://github.com/users/hugodelahousse/projects/1
- **Share service:** [web/share-worker](web/share-worker/README.md), the Cloudflare Worker behind
  share links.

## Quick start

```sh
scripts/peek --list      # every screen you can open
scripts/peek detail/iba.negroni --png   # check a screen while editing, no simulator
scripts/test --fast      # app tests, no simulator
scripts/run              # build, install and launch on this worktree's simulator
scripts/shot detail/iba.negroni         # final screenshot, on the simulator
scripts/check            # lint + all tests; run before pushing (there is no CI)
```

## Design docs

- [Art direction](docs/art-direction/README.md): the four directions; the app uses **C · Low Light**.
- [Illustration style](docs/illustration-style.md): the painterly-dimensional style for all
  illustrations (cocktails, bar interiors, characters), with prompts, a moodboard and a review
  checklist.
- [App Store copy](docs/store/app-store.md): subtitle, promo text and description.

## README images

The README's App Store-style screenshots and icon in `docs/readme/` are Riso captures from
`scripts/shot` with a caption in the app's Riso faces. To refresh them, run
[docs/readme/make-images.sh](docs/readme/make-images.sh) (needs ImageMagick and uv).
