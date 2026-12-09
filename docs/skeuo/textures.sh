#!/usr/bin/env bash
# Regenerate every surface texture (Codex image gen, ~1 min each, run in parallel), then cut them out.
# Usage: textures.sh [name…]   (default: all)
set -euo pipefail
cd "$(dirname "$0")"
all="a1-walnut-counter:portrait a2-slate-tile:landscape a3-enamel-key:landscape a4-brass-rail:landscape
a5-paper-chit:portrait a6-enamel-round:square b1-leather-cover:portrait b2-ivory-page:portrait
b3-leather-tab:landscape b4-tipped-plate:portrait b5-ribbon:portrait c1-mirror-backbar:portrait
c2-glass-door:portrait c3-hang-tag:landscape c4-bottles:landscape c5-glass-knob:square
c6-brass-label-frame:landscape"
for item in $all; do
  n="${item%%:*}"
  if [ $# -eq 0 ] || [[ " $* " == *" $n "* ]]; then ./generate.sh "$n" "${item##*:}" & fi
done
wait
rm -f textures/*.log
./cutout.sh >/dev/null && echo "cut out → mockups/assets/"
