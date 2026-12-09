#!/usr/bin/env bash
# Build catalog bottles: Assets/catalog-3d/<id>.usdz + artifacts/catalog-3d/renders/<id>.png.
# Usage: tools/catalog-3d/build.sh [--no-render] [--no-usdz] [ids...]   ($BLENDER: Blender 4.2+)
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
blender="${BLENDER:-$(command -v blender || echo /Applications/Blender.app/Contents/MacOS/Blender)}"
"$blender" -b --factory-startup --python "$here/build.py" -- "$@" 2>&1 | grep -E '^(render|usdz) |Error|Traceback|^  File' || true
