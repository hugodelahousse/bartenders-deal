#!/bin/bash
# Rebuilds the README's images in docs/readme/: four frames of the App Store set, as scripts/store-shots
# last composed them (run that first), and the app icon. Saved as JPEG (quality 85), 600 px wide.
# Usage: scripts/store-shots && docs/readme/make-images.sh
# Needs ImageMagick (`magick`).
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
out="$root/docs/readme"

# README image=frame id in store/frames.json
for pair in tonight=01-tonight recipe=03-recipe make-it=04-make-it taste=05-taste; do
  frame="$root/artifacts/store/${pair#*=}.png"
  [ -f "$frame" ] || { echo "error: no $frame, run scripts/store-shots first" >&2; exit 1; }
  magick "$frame" -resize 600x -strip -quality 85 "$out/${pair%%=*}.jpg"
done

# The Riso app icon, dark appearance, from its Icon Composer layers (back to front).
icon="$root/App/AppIcon.icon/Assets"
magick -size 1024x1024 xc:black "$icon/ground-dark.png" -composite "$icon/contents-dark.png" \
  -composite "$icon/glass-dark.png" -composite \
  \( -size 1024x1024 xc:none -fill white -draw "roundrectangle 0,0 1023,1023 230,230" \) \
  -alpha set -compose DstIn -composite -resize 240x -strip -colors 256 "$out/icon.png"
cat "$out"/*.jpg "$out/icon.png" | wc -c | awk '{ printf "%d KB in docs/readme\n", $1 / 1024 }'
