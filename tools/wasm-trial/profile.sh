#!/bin/bash
# profile.sh: builds both modules with function names, then prints the stage timings and the
# hottest functions. See js/profile.mjs.
set -euo pipefail
cd "$(dirname "$0")"
home="${SWIFT_WASM_HOME:-$HOME/.swift-wasm}"
python3 sync.py embedded
PLATE_VARIANT=embedded PLATE_PROFILE=1 "$home/toolchain/usr/bin/swift" build -c release --jobs 6 \
  --swift-sdks-path "$home/sdks" --swift-sdk swift-6.4.4-RELEASE_wasm-embedded \
  --scratch-path build/.profile >build/profile.log 2>&1 || { grep error: build/profile.log; exit 1; }
bin="$(find build/.profile -name PlateWasm.wasm | head -1)"
npx wasm-opt -Oz -g --all-features "$bin" -o build/profile.wasm
(cd raster && CARGO_PROFILE_RELEASE_STRIP=false cargo build --release \
  --target wasm32-unknown-unknown --target-dir ../build/.raster-profile 2>/dev/null)
cp build/.raster-profile/wasm32-unknown-unknown/release/raster.wasm build/raster-profile.wasm
node js/profile.mjs
rm -rf build/cpuprofile
for job in "riso iba.cosmopolitan svg" "riso iba.mint-julep svg" "riso iba.cosmopolitan png" "engraved iba.cosmopolitan png"; do
  echo "== $job"
  # shellcheck disable=SC2086
  node --cpu-prof --cpu-prof-dir=build/cpuprofile js/profile.mjs hot $job
  node js/hot.mjs build/cpuprofile
  rm -rf build/cpuprofile
done
