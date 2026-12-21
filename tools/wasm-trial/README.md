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

## Toolchain

    ~/.swift-wasm/toolchain    swift.org Swift 6.4.4, unpacked from the signed .pkg
    ~/.swift-wasm/sdks         its WebAssembly SDK

Nothing else on the Mac points at it. Remove it with `rm -rf ~/.swift-wasm`.
