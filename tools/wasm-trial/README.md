# WebAssembly trial (#218)

The cocktail renderer as a WebAssembly module, to find out whether size, speed and fidelity hold up.
A trial: nothing in `Packages/` changes, and nothing here ships.

`build.sh` copies the renderer's own sources (`sync.py`), makes the few edits a small build needs,
and compiles them with the Swift 6.4.4 WebAssembly SDK in `~/.swift-wasm`.

    ./build.sh embedded     # also: core, slim, full
    npm ci --ignore-scripts
    (cd native && swift build -c release --scratch-path ../build/.native)
    "$(cd native && swift build -c release --scratch-path ../build/.native --show-bin-path)/native" build/native
    node js/parity.mjs build/embedded.wasm

`PLATE_PACKAGES=<another checkout>/Packages` before any of these draws that checkout's version.

Then, all from this folder (results are on the issue):

| Command | What it does |
|---|---|
| `node js/parity.mjs build/embedded.wasm` | every seed drink against the app's SVG |
| `node js/bench.mjs build/embedded.wasm` | load, cold and warm drawing times |
| `./profile.sh` | time per stage and the hottest functions, both modules |
| `node js/shots.mjs`, `js/sheet.sh`, `js/diff.sh` | Chrome and WebKit renders, side by side with the app's, and how far off |
| `node js/grain.mjs` | what the riso grain costs a page |
| `node js/web-card.mjs` | the trimmed card: no top line on riso, no gap above the drink |
| `raster/build.sh` | SVG to PNG (resvg, Rust). First: `uv run --with fonttools --with brotli tools/fonts.py ../../Packages/CocktailPlates/Sources/CocktailPlates/Resources/Fonts raster/fonts` |
| `node js/raster-bench.mjs`, `node js/all-drinks.mjs`, `node worker/bench.mjs` | PNG times and sizes: one drink, all of them, and as Worker requests |

### Recipe to PNG without SVG

`fast/` is a small rasteriser for exactly what these drawings use. Swift writes the drawing as a list of
numbers (`Shims/Slim/SceneBytes.swift`), `fast/src/scene.rs` draws it, `fast/src/png.rs` writes a
256-colour PNG. It refuses anything it doesn't know (text and paper, so far). resvg (`raster/`) stays as
the reference it's checked against.

| Command | What it does |
|---|---|
| `fast/build.sh` | builds `build/plate-raster.wasm` |
| `node js/compare.mjs [1200\|180\|32]` | every drink against resvg, before and after the PNG |
| `node js/fast-bench.mjs` | times per part over every drink, and CPU of a new process's first requests |
| `node worker/bench.mjs` | the Worker in Cloudflare's runtime, on this machine |

`worker/` is a throwaway Worker for local runs only. Never deploy it.

## Toolchain

    ~/.swift-wasm/toolchain    swift.org Swift 6.4.4, unpacked from the signed .pkg
    ~/.swift-wasm/sdks         its WebAssembly SDK

Nothing else on the Mac points at it. Remove it with `rm -rf ~/.swift-wasm`.
