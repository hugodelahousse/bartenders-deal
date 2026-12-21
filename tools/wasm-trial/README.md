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

`worker/` is a throwaway Worker for local runs only. Never deploy it.

## Toolchain

    ~/.swift-wasm/toolchain    swift.org Swift 6.4.4, unpacked from the signed .pkg
    ~/.swift-wasm/sdks         its WebAssembly SDK

Nothing else on the Mac points at it. Remove it with `rm -rf ~/.swift-wasm`.
