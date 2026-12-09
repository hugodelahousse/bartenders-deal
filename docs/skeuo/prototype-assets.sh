#!/usr/bin/env bash
# Export the Back Bar prototype's painted slices at @3x into the AppFeatures package.
# Caps that hold detail (eyelet, rivets) are split out so they scale uniformly instead of smearing.
set -euo pipefail
cd "$(dirname "$0")"
A=mockups/assets
R=../../Packages/AppFeatures/Sources/AppFeatures/DesignSystem/Experimental/Resources
mkdir -p "$R"
# Cabinet door (9-slice): 130 px frame → 22 pt @3x = 66 px.
magick $A/c2-door-plain.png -resize 50.8% -strip "$R/skeuo-door@3x.png"
# Hang tag (3-slice) at 36 pt tall @3x = 108 px: left cap (string + eyelet) | middle | right cap.
magick $A/c3-hang-tag.png -resize x108 +repage -write mpr:t +delete \
  \( mpr:t -crop 80x108+0+0 +repage -strip -write "$R/skeuo-tag-left@3x.png" +delete \) \
  \( mpr:t -gravity east -crop 14x108+0+0 +repage -strip -write "$R/skeuo-tag-right@3x.png" +delete \) \
  \( mpr:t -crop 40x108+120+0 +repage -strip -write "$R/skeuo-tag-mid@3x.png" +delete \) null: 2>/dev/null || true
# Brass label frame (3-slice) at 40 pt tall @3x = 120 px.
magick $A/c6-brass-label-frame.png -resize x120 +repage -write mpr:f +delete \
  \( mpr:f -crop 50x120+0+0 +repage -strip -write "$R/skeuo-frame-left@3x.png" +delete \) \
  \( mpr:f -gravity east -crop 50x120+0+0 +repage -strip -write "$R/skeuo-frame-right@3x.png" +delete \) \
  \( mpr:f -crop 40x120+150+0 +repage -strip -write "$R/skeuo-frame-mid@3x.png" +delete \) null: 2>/dev/null || true
# The same tag uncut, to show what naive 9-slicing does at accessibility sizes.
magick $A/c3-hang-tag.png -resize x108 -strip "$R/skeuo-tag@3x.png"
# Cut-glass knob, 44 pt @3x.
magick $A/c5-glass-knob.png -resize 132x132 -strip "$R/skeuo-knob@3x.png"
# Back-bar plate (page background), screen width 402 pt @3x.
magick $A/c1-mirror-backbar.png -resize 1206x -quality 85 -strip "$R/skeuo-backbar@3x.jpg"
for f in "$R"/*; do echo "$(basename "$f") $(magick identify -format '%wx%h' "$f") $(du -h "$f" | cut -f1)"; done
magick ../illustration-style/moodboard/hits/negroni.jpg -resize 640x -quality 82 -strip "$R/skeuo-sample-negroni.jpg"
magick ../illustration-style/moodboard/hits/daiquiri.jpg -resize 640x -quality 82 -strip "$R/skeuo-sample-daiquiri.jpg"
