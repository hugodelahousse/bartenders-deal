#!/bin/bash
# raster/build.sh: the SVG to PNG module, without and with text, into build/raster-*.wasm.
set -euo pipefail
cd "$(dirname "$0")"
for v in plain text; do
  features=""; [ "$v" = plain ] || features="--features text"
  cargo build --release $features --target wasm32-unknown-unknown --target-dir ../build/.raster
  (cd .. && npx wasm-opt -O3 --all-features build/.raster/wasm32-unknown-unknown/release/raster.wasm \
    -o "build/raster-$v.wasm")
done
node ../js/sizes.mjs ../build/raster-plain.wasm ../build/raster-text.wasm
