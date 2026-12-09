#!/usr/bin/env bash
# Turn generated textures (objects on black) into trimmed PNGs with alpha, for the mockups and the
# SwiftUI prototype. Full-frame plates (counter, cover, page, back bar) are only resized.
# Usage: cutout.sh  → mockups/assets/*.png
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p mockups/assets
for f in textures/*.jpg; do
  n="$(basename "${f%.jpg}")"; out="mockups/assets/$n.png"
  case "$n" in
    a1-*|b1-*|c1-*|c4-*) magick "$f" -resize 1024x1024\> "$out" ;;
    # Paper plates: trim the black margin the model leaves, calm the saturation (paper read too orange).
    b2-*|b4-*) magick "$f" -bordercolor black -border 2 -fuzz 12% -trim +repage -shave 6x6 -modulate 100,72,100 -resize 1024x1024\> "$out" ;;
    *)
      # Key out the black: flood-fill from the corners with a fuzz, keep the object and its shadow core.
      magick "$f" -alpha set -fuzz 7% -fill none \
        -draw "color 0,0 floodfill" -draw "color %[fx:w-1],0 floodfill" \
        -draw "color 0,%[fx:h-1] floodfill" -draw "color %[fx:w-1],%[fx:h-1] floodfill" \
        -channel A -morphology Erode Disk:1 -blur 0x1 +channel -trim +repage "$out" ;;
  esac
  echo "$out $(magick identify -format '%wx%h' "$out")"
done
# Colour variants (painted once, recoloured): ember enamel key for the primary action / selected tab.
magick mockups/assets/a3-enamel-key.png -modulate 104,260,95 mockups/assets/a3-enamel-key-ember.png
magick mockups/assets/b3-leather-tab.png -modulate 165,165,108 mockups/assets/b3-leather-tab-ember.png
# Tipped-in plate: keep only the mount and its brass corners, and open the black window so art shows through.
magick mockups/assets/b4-tipped-plate.png -crop 548x716+64+118 +repage -alpha set -fuzz 4% -fill none \
  -draw "color %[fx:w/2],%[fx:h/2] floodfill" mockups/assets/b4-plate-mount.png
# Cabinet door: paint out the knob (it would smear when the edge stretches); the knob is its own layer.
magick mockups/assets/c2-glass-door.png \( +clone -crop 120x150+790+330 \) -geometry +790+540 -composite mockups/assets/c2-door-plain.png
echo variants ok
