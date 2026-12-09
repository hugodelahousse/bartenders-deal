#!/usr/bin/env bash
# Usage: docs/skeuo/mockups/render.sh <page.html>…  → docs/skeuo/<page>.jpg
# Installs playwright-core (drives the installed Google Chrome) into artifacts/ on first run.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(git -C "$here" rev-parse --show-toplevel)"
pw="$root/artifacts/node"
[ -d "$pw/node_modules/playwright-core" ] || npm i --silent --prefix "$pw" playwright-core@1.58.2 >/dev/null
PW_CORE="$pw/node_modules/playwright-core" node "$here/render.cjs" "$@"
