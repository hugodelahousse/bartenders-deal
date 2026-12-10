#!/usr/bin/env bash
# Render every mockups/*.html (except _partials and boards) to PNG @3x (1206x2622),
# then boards/*.html to artifacts/art-direction/ (gitignored; publish with scripts/publish-shots).
# Usage: docs/art-direction/render.sh [name-glob]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
shots="$here/../../artifacts/art-direction"; out="$shots/screens"
mkdir -p "$out" "$shots" "$here/.build"
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
status=$(cat "$here/mockups/_status.html")
for f in "$here"/mockups/${1:-*}.html; do
  [[ -e $f ]] || continue
  n=$(basename "$f" .html); [[ $n == _* ]] && continue
  # inline the shared status bar partial
  python3 - "$f" "$here/.build/$n.html" "$status" <<'PY'
import sys; src,dst,st=sys.argv[1:4]
open(dst,'w').write(open(src).read().replace('<!--STATUS-->',st).replace('href="_phone.css"','href="../mockups/_phone.css"').replace('../assets/','../assets/'))
PY
  "$chrome" --headless=new --screenshot="$out/$n.png" --window-size=402,874 --force-device-scale-factor=3 \
    --hide-scrollbars --virtual-time-budget=10000 --allow-file-access-from-files "file://$here/.build/$n.html" >/dev/null 2>&1
  echo "rendered $n"
done
for f in "$here"/boards/${1:-*}.html; do
  [[ -e $f ]] || continue
  n=$(basename "$f" .html)
  w=$(grep -o 'data-size="[0-9]*x[0-9]*"' "$f" | head -1 | sed 's/.*"\(.*\)x.*/\1/'); h=$(grep -o 'data-size="[0-9]*x[0-9]*"' "$f" | head -1 | sed 's/.*x\([0-9]*\)"/\1/')
  "$chrome" --headless=new --screenshot="$shots/$n.png" --window-size=${w},${h} --force-device-scale-factor=1 \
    --hide-scrollbars --virtual-time-budget=10000 --allow-file-access-from-files "file://$f" >/dev/null 2>&1
  echo "board $n"
done
