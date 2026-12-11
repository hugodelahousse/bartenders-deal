#!/bin/bash
# Rebuilds the README's App Store-style screenshots in docs/readme/: each is a shipped route in
# the Riso art style, captured with scripts/shot, under a caption set in the app's Riso faces.
# Saved as JPEG (quality 80), 600 px wide.
# Usage: docs/readme/make-images.sh [--no-capture]   (reuses artifacts/readme/*.png)
# Needs ImageMagick (`magick`) and uv (`uvx`, to unpack the app's .woff2 fonts for ImageMagick).
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
out="$root/docs/readme"
raw="$root/artifacts/readme"
mkdir -p "$raw/fonts"

# name | route and --do actions | eyebrow | caption (\n for a line break)
shots=(
  "recipe|detail/iba.negroni/riso|RECIPES|EVERY CLASSIC,\nREADY TO POUR"
  "tonight|home/riso|YOUR BAR|WHAT CAN I\nMAKE TONIGHT?"
  "make-it|makeit/iba.negroni/step2/riso|STEP BY STEP|ONE STEP\nAT A TIME"
  "taste|search/explore/riso --do dismiss|BY TASTE|DRINKS\nYOU'LL LOVE"
)

# The app's Riso faces (CocktailPlates) ship as .woff2, which ImageMagick can't read.
fonts="$root/Packages/CocktailPlates/Sources/CocktailPlates/Resources/Fonts"
display="$raw/fonts/BigShouldersDisplay-800.ttf"
mono="$raw/fonts/IBMPlexMono-400.ttf"
[ -f "$display" ] || uvx --from 'fonttools[woff]' fonttools ttLib.woff2 decompress \
  -o "$display" "$fonts/BigShouldersDisplay-800-latin.woff2"
[ -f "$mono" ] || uvx --from 'fonttools[woff]' fonttools ttLib.woff2 decompress \
  -o "$mono" "$fonts/IBMPlexMono-400-latin.woff2"

stock='#0E0D12' paper='#EFE7D9' yellow='#FFE800' pink='#FF48B0'
W=1290 H=2400 pw=1010 # panel size, phone width
ph=$((pw * 2622 / 1206)) r=120 px=$(((W - pw) / 2)) py=700

for entry in "${shots[@]}"; do
  IFS='|' read -r name route eyebrow caption <<<"$entry"
  png="$raw/$name.png"
  if [ "${1:-}" != "--no-capture" ]; then
    # shellcheck disable=SC2086 # route carries its --do actions
    "$root/scripts/shot" $route --out "$png"
  fi
  caption=$(printf '%b' "$caption")
  # The phone: the screenshot with rounded corners inside a dark bezel.
  magick "$png" -resize "${pw}x${ph}!" \
    \( -size "${pw}x${ph}" xc:none -fill white -draw "roundrectangle 0,0 $((pw - 1)),$((ph - 1)) $r,$r" \) \
    -alpha set -compose DstIn -composite \
    \( -size "${pw}x${ph}" xc:none -fill none -stroke '#3a3742' -strokewidth 10 \
      -draw "roundrectangle 4,4 $((pw - 5)),$((ph - 5)) $r,$r" \) -compose Over -composite \
    "$raw/$name-phone.png"
  # The panel: grainy stock, a yellow mono eyebrow, the caption in paper with a pink offset like
  # the app's titles, and the phone running off the bottom edge.
  magick -size "${W}x${H}" xc:"$stock" \
    \( -size "${W}x${H}" xc:gray50 +noise Gaussian -colorspace gray -blur 0x0.6 \
      -evaluate multiply 0.06 \) -compose Plus -composite \
    -gravity north \
    -font "$mono" -pointsize 44 -kerning 10 -fill "$yellow" -annotate +0+120 "$eyebrow" \
    -font "$display" -pointsize 150 -kerning 2 -interline-spacing -18 \
    -fill "$pink" -annotate +7+217 "$caption" \
    -fill "$paper" -annotate +0+210 "$caption" \
    -gravity northwest "$raw/$name-phone.png" -geometry "+$px+$py" -compose Over -composite \
    -resize 600x -strip -quality 80 "$out/$name.jpg"
done

# The Riso app icon, dark appearance, from its Icon Composer layers (back to front).
icon="$root/App/AppIcon-Riso.icon/Assets"
magick -size 1024x1024 xc:black "$icon/ground-dark.png" -composite "$icon/contents-dark.png" \
  -composite "$icon/glass-dark.png" -composite \
  \( -size 1024x1024 xc:none -fill white -draw "roundrectangle 0,0 1023,1023 230,230" \) \
  -alpha set -compose DstIn -composite -resize 240x -strip -colors 256 "$out/icon.png"
cat "$out"/*.jpg "$out/icon.png" | wc -c | awk '{ printf "%d KB in docs/readme\n", $1 / 1024 }'
