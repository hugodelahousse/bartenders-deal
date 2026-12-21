#!/bin/bash
# fast/build.sh: the display list to PNG module, into build/plate-raster.wasm.
set -euo pipefail
cd "$(dirname "$0")"
cargo build --release --target wasm32-unknown-unknown --target-dir ../build/.fast
cd .. && npx wasm-opt -O3 --all-features build/.fast/wasm32-unknown-unknown/release/plate_raster.wasm -o build/plate-raster.wasm
node js/sizes.mjs build/plate-raster.wasm
