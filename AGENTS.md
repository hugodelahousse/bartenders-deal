# AGENTS.md

Bartenders Deal: native iPhone cocktail app. SwiftUI, iOS 26 minimum, Swift 6 (strict concurrency).

## Layout
- `project.yml`: XcodeGen spec for the thin app target in `App/`. The `.xcodeproj` is generated and
  gitignored; the scripts regenerate it when needed. Don't edit or commit it.
- `Packages/AppFeatures`: all app/feature code and its tests (logic + snapshots). It depends on
  `Packages/RecipeKit` (data model) by path.
- `Packages/RecipeKit`: pure-Swift model, tested with `swift test` on macOS.
- `Packages/CatalogKit`: the liquor/ingredient catalog (categories, items, recipe-ingredient mapping),
  pure Foundation, tested with `swift test` (also runs on Linux). The app draws catalog art
  procedurally (`CocktailPlates/Catalog`, generic bottles, never a brand). The painted bottles in
  `Assets/catalog/` show real labels and are not bundled (#182).
- `Packages/PlateWasm`: the same drink drawings as a WebAssembly module for the website, compiled from
  CocktailPlates' and RecipeKit's own files. After changing how a drink is drawn, run
  `scripts/plate-wasm` and commit `web/plate/plate.wasm`: a CocktailPlates test fails until you do.
  Its README lists what those shared files can't use (key paths, regular expressions…).
- `web/plate`: the website's pictures of drinks, drawn on request: `pictures.ts` lays them out, and
  `raster/` (Rust) turns the renderer's drawing into a PNG. See its README.
- `web/share-worker`: the website, https://lastwordbar.app, and the share-link service (Cloudflare
  Worker + KV, TypeScript), see its README.
  `scripts/test` runs its tests with Node 24+; `npm run deploy` there deploys it.
- `scripts/`: the dev loop below. Bash 3.2, shared code in `scripts/lib.sh`.

## Dev loop
**Iterate without a simulator.** While editing, check screens with `scripts/peek <route>` and logic
with `scripts/test --fast --only AppFeaturesTests/<Suite>`. Both run the app natively and hidden on
the Mac through [simless](https://github.com/abacusai/simless): one process and well under 0.5 GB
per worktree, against about 300 processes and 3 GB for a booted simulator. Several worktrees run at
once on this Mac, so boot a simulator only for what simless can't show:
- the final look: `scripts/shot` for review screenshots, once the screen is right in `peek`
- `scripts/check` before pushing (the full test run and real touches)
- glass, the status bar, exact line breaks, animations, Live Activities, Siri, widgets, iCloud,
  photo pickers and the on-device model
- `scripts/perf`

Read `peek`'s tree first (roles, labels, identifiers, frames); add `--png` when colors, art or
clipping matter. Its `issues` are hints: many are existing, intended designs, so fix those your
change adds. When you're done with the simulator, `scripts/sim delete` it.

The other scripts target **this worktree's own simulator** (`bd/<branch>/<device>`, cloned from a shared
template) by UDID, and builds into this worktree's `DerivedData/`. Never use `booted`, the default
simulator, or Xcode's DerivedData. Outputs go to `artifacts/` (gitignored).

| Command | What it does | Typical time |
|---|---|---|
| `scripts/peek <route> [--png] [--dark] [--text-size ax3] [-- STEP...]` | **the default UI check, no simulator**: hot-reload your edits, print the route's accessibility tree; `--png` also saves `artifacts/peek/`. Steps drive it first: `-- tap "#recipes.mood.sour"` (`type`, `swipe`, `longpress`, `wait-for`; see the script's header) | ~3s |
| `scripts/peek --all` \| `--stop` | render every route (finds crashes) \| stop this worktree's host (it also stops after 30 idle minutes) | ~1min |
| `scripts/test --fast [--only AppFeaturesTests/Suite]` | **the default while iterating, no simulator**: AppFeatures tests only, through simless | ~1s for a suite, plus a build after edits |
| `scripts/run [--route ID] [--console]` | incremental build, install, launch | ~4s |
| `scripts/shot <route> [--dark] [--device "iPhone 17 Pro Max"] [--do ACTION]...` | build, launch into route with seeded data, optionally drive the UI, wait for idle, PNG in `artifacts/screenshots/` | ~4s |
| `scripts/shot --list` | list routes | |
| `scripts/test [--only AppFeaturesTests/Suite] [--snapshots] [--model]` | AppFeatures tests on the sim, with `swift test` on the logic packages in parallel. `--snapshots` also renders every route and component to `artifacts/snapshots/`; `--model` runs the real on-device model tests | ~4s |
| `scripts/check [--fix]` | swift-format lint, then all tests. Run before pushing (there is no CI). | ~5s |
| `scripts/format` | swift-format in place (`.swift-format`), same files `scripts/check` lints | |
| `scripts/perf` | Release build: cold launch + scroll hitch ratio of each route in `perf-budget.json`'s `scroll` list. Before merging perf-sensitive work. | ~30s |
| `scripts/sim [udid\|open\|list\|delete\|clean [--all]]` | `scripts/sim udid` prints just this worktree's UDID (for `xcrun simctl`); others show in Simulator.app / manage clones | |
| `scripts/publish-shots <issue> <file>...` | shrink review images to 1x JPEG, add them to the issue's secret gist, print the markdown for a GitHub comment (issue workflow, step 3) | ~5s |
| `scripts/store-shots [--device ipad] [--captions] [--only ID] [--ground dark\|paper]` | the App Store screenshot sets: shoots each frame in `store/frames.json` on the 6.9" iPhone 17 Pro Max and composes captioned 1320×2868 PNGs (no alpha) into `artifacts/store/`; `--device ipad` does the 13" iPad's, 2064×2752, into `artifacts/store/ipad/`, and `--device duo` iPhone Duo's (open: unfold it first), 2853×2007, into `artifacts/store/duo/`. `--captions` re-composes from the last shots after a caption edit | ~1min |
| `scripts/site-assets [--no-screens]` | the website's images and icons (`web/share-worker/public`): the last `store-shots`' screenshots, riso drinks, favicon, fonts | ~10s |
| `scripts/site-cocktails` | the website's cocktail pages: exports the built-in recipes to `web/share-worker/src/cocktails.json` (commit it; `SiteCocktailsTests` fails while it's stale). Run after changing a seed recipe | ~1min |
| `scripts/app-icons` | redraw the Riso (primary, `App/AppIcon.icon`) and Engraved (`App/AppIcon-Engraved.icon`) app icons from the plate renderer; the app switches icon with the art style | ~20s |
| `scripts/plate-wasm [--install]` | build the website's drink renderer and rasteriser into `web/plate/*.wasm` (needs Rust); `--install` first puts the WebAssembly toolchain in `~/.swift-wasm` | ~25s |
| `scripts/whats-new [version\|Unreleased]` | print a version's `CHANGELOG.md` section as plain text for App Store Connect (What's New, TestFlight's What to Test) | |
| `scripts/testflight [version] [--no-upload]` | Release archive signed for the App Store (API key in `ASC_KEY_ID`/`ASC_ISSUER_ID`/`ASC_KEY_PATH`), upload to TestFlight. CI runs the same script; see Releasing | ~5min |

`--only` takes `Target/Suite` or `Target/Suite/test()`. Swift Testing test ids include the
parameter list: `AppFeaturesTests/RouteSnapshotTests/recipeRow()`, `.../route(_:style:)`. A filter
that matches nothing fails with "0 tests ran" instead of passing.

Simulators are pinned to the `en_US` locale (`pin_locale` in `scripts/lib.sh`), so number and
unit formatting in snapshots doesn't depend on the host's region.

The first `scripts/peek` on a machine installs simless (pinned in `scripts/lib.sh`), and the first in
a worktree builds the app for it, which takes from half a minute to several on a busy Mac. simless
runs the app unsigned, so code that needs an entitlement can crash it: turn it off under
`#if DEBUG` when the `SIMLESS_HEADLESS` environment variable is set, as `RecipeLibrary.live()` does
for iCloud. Tests that can't run there go in `tests.simulatorOnly` in `.simless.json`.

First simulator run in a new worktree takes ~25s on an idle machine (clone, cold build while the simulator
boots in the background); later runs are incremental.
Build output goes to `artifacts/logs/*.log`; on failure the scripts print only the errors.

## Screens, routes, snapshots
- Register every screen in `Routes.all` (`Packages/AppFeatures/Sources/AppFeatures/Routes.swift`),
  one `Route("id") { … }` per line. The builder must be deterministic: seeded data only, no network,
  clock or device state. That gives you `scripts/peek <id>`, `scripts/shot <id>` and a light + dark render (`scripts/test --snapshots`) for free.
- Route ids: `<screen>` or `<screen>/<variant>`, where a variant is a recipe ID or a data shape:
  `browse`, `browse/stress` (1000 rows, the `scripts/perf` scroll route), `detail/iba.negroni`.
- If a screen loads asynchronously, add `.screenshotPending(isLoading)` so `scripts/shot` waits for it.
- Dev-only code stays out of the App Store build: `Routes`, `Fixtures`, the `Automation/` harness and
  every route-only view or fixture helper sit in `#if DEBUG || AUTOMATION`. The scripts build with
  `AUTOMATION` (so `scripts/perf`'s Release build has routes); `scripts/testflight` doesn't, and
  refuses an archive that has them. A new route helper next to its screen goes in such a block too.
- Menus, keyboards and other interaction states: `scripts/shot <route> --do ACTION`, repeatable, run
  in order in the app (`Automation/UIDriver.swift`) before the capture. A target is an accessibility
  identifier, else an exact accessibility label. On a miss, it lists what's on screen.
  - `tap:<target>`: buttons, menu chips, menu rows (`--do tap:Spirit --do tap:Gin`)
  - `touch:<target>`: a tap that first checks a finger would reach the target (the window's hit
    test lands on it); `tap` activates through accessibility, which reaches what touches can't.
    `expect:<target>` fails unless the target is on screen. `scripts/check` runs
    `scripts/shot recipes --do touch:recipes.title` ×7 `--do expect:artStyle.sheet` (#176).
  - `type:<target>=<text>`, or `type:<text>` for the only/focused field (`--do "type:lime"`)
  - `scroll:<target>` scrolls the target to the top of its scroll view (`--do scroll:catalog.owned`)
  - `dismiss` closes menus and the keyboard; `wait:<seconds>` for anything timed
  - Give controls you'll drive a stable `.accessibilityIdentifier("…")` when the label is long or
    not unique. A shot with `--do` turns on the sim's accessibility (`scripts/perf` turns it off).
- For scroll perf, add the route to `perf-budget.json`'s `scroll` list with its own budget.
- Snapshots render, they don't gate, and only on request: `scripts/test --snapshots` renders every
  route (light + dark) and component to `artifacts/snapshots/<TestFile>/`, then prints the count and
  the PNGs that changed since the previous `--snapshots` run. Pixel differences never fail; a render
  error or a crash does. Plain `scripts/test` and `scripts/check` skip them (rendering is most of a
  run). For UI work, look at the screens you touched with `scripts/peek --png`, then once with
  `scripts/shot` when they're done, or run `--snapshots` to sweep every screen. No reference images are committed, so UI changes need no re-recording.
- Use `renderSnapshot(of:as:named:)` (`SnapshotConfig.swift`), not `assertSnapshot`. Component
  snapshots go next to the route tests; always pass `traits:` (e.g. `.init(userInterfaceStyle: .light)`)
  so the image doesn't depend on the simulator's appearance. Rendering is pinned to iPhone 17 Pro /
  iOS 27.2 (`scripts/lib.sh`).
- `scripts/test --strict-snapshots` brings back pixel comparison against `__Snapshots__/` references
  (missing ones are recorded on first run; `--record` re-records; diffs in `artifacts/snapshot-failures/`).
  It's off by default until we commit references, starting with design-system components.

## iPad and iPhone Duo
- Layouts follow the space, never the device or its orientation: `Spread` (two pages, which always
  meet at iPhone Duo's crease) and `ListDetail` (a list with its page beside it, or the phone's one
  stack), in `DesignSystem/Layout`. Intent: "Wide screens" in `docs/user-journeys.md`.
- State that must survive folding or resizing (the open page, make mode, a recipe being edited)
  lives in `DetailPane`, above the layouts. A page inside them is rebuilt when they change.
- `OrientationDelegate` lets iPhone Duo turn and keeps other iPhones in portrait, by the display's
  shape; Info.plist can't tell them apart. Check closed and on its side too: 594×432 to lay out in,
  with the bar at either edge.
- Look at a screen on both: `scripts/peek <route> --device ipad --png`,
  `scripts/shot <route> --device "iPad Pro 13-inch (M5)"` and `--device "iPhone Duo"` (Xcode 27.3's
  own runtime; `BD_DUO_RUNTIME` overrides it). `shot` captures whichever Duo display is lit; fold it
  in Simulator's Device menu. Tap controls near the crease for real: what's drawn there can miss
  touches.

## Recipe data
- The app opens `RecipeLibrary.live()` at launch: RecipeKit's on-disk SwiftData store, with the
  bundled seeds (IBA + common classics) imported every launch (idempotent; only new or newer-revision recipes are written).
  `AppServices.shared` holds it (with the bars) for the app and its intents, and `AppRoot()` shows it on a normal launch; `-route` launches use fixtures instead.
- Routes, tests and previews use `Fixtures` (the same seed in a shared in-memory store), never the
  live store: `Fixtures.recipe("iba.negroni")`, `Fixtures.library.recipes` (IBA + classics, by name),
  `Fixtures.stressRecipes(count:)`, `.modelContainer(Fixtures.library.container)` for `@Query` views.
  Recipe IDs are `iba.<slug>` (`Resources/iba-cocktails.json`) or `common.<slug>` for classics that
  aren't on the IBA list (`Resources/common-cocktails.json`, `source: "classic"`), both in
  `Packages/RecipeKit/Sources/RecipeKit/`. A new classic must not duplicate an IBA drink, and every
  ingredient must map to a CatalogKit item (the seed tests check both).
- `scripts/test` runs RecipeKit's and CatalogKit's tests with `swift test` (macOS) before the simulator tests.

## Importing from a link
- `AppFeatures/URLImport`: `RecipeURLImporter` fetches a page on device, `WebRecipe` reads it
  (JSON-LD, then microdata/RDFa, then the visible text), `WebRecipeReader` maps it through the
  free-form pipeline (`RecipeAssembler`). Fix amounts and units there, not in a second parser.
- Tests read saved pages (`Tests/AppFeaturesTests/URLImport/*.html`), never the network. To add
  one: a line in `tools/url-import/corpus.tsv`, `tools/url-import/trim.py` on the saved page, and
  what it must import as in `URLImportTests.corpus`.
- `tools/url-import/smoke [url…]` fetches the corpus (or the given pages) live and prints what
  imports. Manual, not part of `scripts/check`.
- Share › Last Word: the `ShareExtension` target (`App/ShareExtension`, entry point and
  `SharePage.js`) puts the page in `ShareInbox` (`Packages/ShareInboxKit`, App Group container);
  `HomeView.openSharedPage` reads it when the app becomes active.

## Sharing
- Share links are `https://<share service>/r/<id>` (`ShareLinks` in AppFeatures). The app uploads a
  RecipeKit `SharePayload` (versioned format, never notes); the Worker draws its
  pictures from that (`web/share-worker/src/drawings.ts`). The app imports links through `ShareImporter` (fresh `user.<uuid>` IDs, `Recipe.importedFrom` for
  duplicates/updates). Changing the share format: bump `SharePayload.currentVersion`, keep reading
  older versions.
- Routes and tests never touch the network: `ShareImportModel(payload:library:)` and a fake
  `ShareClient`.

## User journeys
The app is designed around a few user journeys for home enthusiasts: make something now, find a
specific drink, make it step by step, explore by taste. They live in
[`docs/user-journeys.md`](docs/user-journeys.md): read it before any UI/UX change.
- Every PR that changes UI names the journey it serves and answers the doc's checklist.
- When a journey or its information hierarchy changes, update the doc in the same PR.

## App Store screenshots
- `store/frames.json` is the one file for the sets: frame order, captions (headline + subline),
  the route and `--do` actions each frame shoots, and an optional overlay (a second shot cropped
  and laid over the phone, like the Live Activity on the Make it frame). Order follows the user
  journeys; the first three carry the pitch, since they show in search results.
- Its `devices` name each set's simulator and size. The iPhone set is the frames as written; a
  frame's `ipad` or `duo` object changes it on the 13" iPad or iPhone Duo (another route, actions,
  overlay crop or caption: a new route drops the iPhone's actions and overlay), and `"skip": true`
  leaves it out. The iPad set is portrait: iPadOS 26 won't let an app turn its own window, and
  simctl can't turn the simulator. The Duo set is its inner display open as a book, which the
  simulator captures on its side (2853×2007): the Duo boots closed, so unfold it first
  (Simulator's Device menu, or `agent-device fold open`); a closed Duo's portrait shot stops the
  compositor. The compositor's per-device spacing is `Layout` in `StoreFrame`; it also paints over
  the window-resize grip iPadOS draws in the bottom corner.
- Check every frame at full size for brand names the app itself shows (catalog items such as
  Green Chartreuse or Aperol under "Missing:", "IBA" on a recipe's source line): the iPad's
  bigger screen shows more rows than the iPhone's.
- Captions: short, benefit-led, no trademarks and no "IBA" (`store/listing.test.ts` checks every
  set's). Feature drinks without brand ingredients or renamed drinks. Edit a caption, then
  `scripts/store-shots --captions` (~5s; add `--device ipad` or `duo` for those sets).
- The compositor is `Packages/CocktailPlates/Sources/StoreFrame`: the app's dark riso look (paper
  caps over pink offset ink on soy-black, the plates' condensed and mono faces, a drawn bezel).
  `"ground": "paper"` in the manifest, or `--ground paper`, prints it on the plates' paper instead.

## Releasing
- `CHANGELOG.md` is the release notes. Before a release, rename its `## Unreleased` to
  `## <version> (<date>)`, add an empty `## Unreleased` above, and commit; then tag that commit.
  `scripts/testflight` refuses to upload a version without a section and prints its notes for
  TestFlight's What to Test; `scripts/whats-new <version>` prints them for the App Store's What's New.
- `git tag v1.x.y && git push origin v1.x.y` sends that commit to TestFlight:
  `.github/workflows/testflight.yml` runs `scripts/testflight 1.x.y` on the `xcode-27` macOS runner.
  The version comes from the tag (1.0.0 is the App Store launch; project.yml's `MARKETING_VERSION`
  is the default for local runs). The build number is the commit count on that commit
  (`git rev-list --count HEAD`): it only grows along main, so every upload gets a new one.
- Actions › TestFlight › Run workflow on `main` does the same without a tag, with the version you type.
- Signing is cloud-managed through an App Store Connect API key, stored as the
  `testflight` environment's secrets (`ASC_KEY_P8`, `ASC_KEY_ID`, `ASC_ISSUER_ID`). Only `main` and
  `v*` tags can use that environment.
- Only the export signs. The archive is unsigned, then signed ad hoc with project.yml's entitlements
  (the export copies them from there), so no run needs an Apple Development certificate (#232). The
  script stops before uploading if the exported app or an extension is missing one. Fallback:
  `--development-signing`, also a checkbox on Run workflow; each CI run then makes a certificate.
- Locally: export the three `ASC_*` variables and run `scripts/testflight [version]` from a clean
  checkout. Add `--no-upload` to sign and check the App Store build without sending it, or
  `--archive-only` to check the archive without a key or the developer account.
- Only push a release tag when Hugo asks for a release.

## Conventions
- New feature code goes in `Packages/AppFeatures` (or a new package), not `App/`.
- Swift Testing (`@Test`, `#expect`) for new tests.
- Keep `scripts/check` green; format with `scripts/format`.
- No new dependencies without saying why in the PR.
- A PR that changes something users see or feel adds a line under `## Unreleased` in
  `CHANGELOG.md`, in the same PR: what they'll notice, in plain words, no issue numbers or code
  (the header there has examples). Scripts, tests, docs and refactors get no line.

## Issue workflow
1. Work on a branch `issue-<n>-<slug>` in its own worktree. Stay within the issue's scope.
2. Open a PR early with `Closes #<n>` in the body; commit in small steps and push as you go.
3. When done, publish screenshots of what you built with `scripts/publish-shots <n> <files…>`: it
   shrinks them to 1x JPEG (`--png` for transparency or small text), adds them to the issue's
   secret gist (`bartenders-deal #<n> screenshots`, created on first use), and prints commit-pinned
   markdown. Comment on the issue with a short summary and that markdown. Never commit review
   screenshots to this repo.
   Then `gh issue edit <n> --remove-label status:working --add-label status:review`.
4. Feedback arrives as issue/PR comments. Address it, then repeat step 3.
5. Don't merge your own PR. Delete simulator clones you no longer need (`scripts/sim delete`).
