#!/bin/bash
# build.sh [embedded|core|slim|full]: the WebAssembly module, into build/<variant>.wasm. See README.md.
set -euo pipefail
cd "$(dirname "$0")"
variant="${1:-embedded}"
home="${SWIFT_WASM_HOME:-$HOME/.swift-wasm}"
python3 sync.py "$variant"
sdk=swift-6.4.4-RELEASE_wasm
[ "$variant" != embedded ] || sdk="$sdk-embedded"
export PLATE_VARIANT="$variant"
"$home/toolchain/usr/bin/swift" build -c release --jobs 6 \
  --swift-sdks-path "$home/sdks" --swift-sdk "$sdk" \
  --scratch-path "build/.$variant"
mkdir -p build
cp "build/.$variant/release/PlateWasm.wasm" "build/$variant.raw.wasm"
npx wasm-opt -Oz --strip-debug --strip-producers --enable-bulk-memory --enable-sign-ext \
  --enable-nontrapping-float-to-int --enable-mutable-globals --enable-multivalue \
  --enable-reference-types "build/$variant.raw.wasm" -o "build/$variant.wasm"
node js/sizes.mjs "build/$variant.raw.wasm" "build/$variant.wasm"
