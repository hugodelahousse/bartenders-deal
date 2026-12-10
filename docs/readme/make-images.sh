#!/bin/bash
# Rebuilds the README hero banner and framed screenshots from scripts/shot captures.
# Usage: docs/readme/make-images.sh <dir>, where <dir> holds raw captures named <file>.png:
#   browse          scripts/shot browse --do tap:Source --do tap:IBA --do dismiss
#   saved           scripts/shot browse/saved
#   detail-negroni  scripts/shot detail/iba.negroni
#   detail-maitai   scripts/shot detail/iba.mai-tai/oz-x2
#   detail-zombie   scripts/shot detail/iba.zombie
#   detail-mojito   scripts/shot detail/iba.mojito
#   notes           scripts/shot detail/iba.negroni/notes
#   makeit          scripts/shot makeit/iba.negroni/step3
#   lockscreen      scripts/shot activity/lockscreen
#   mybar           scripts/shot mybar
#   mybar-bars      scripts/shot mybar/bars
#   freeform-typed  scripts/shot editor/freeform/typed
# Stick to IBA drinks: they have painted art. Every *.png in <dir> gets framed.
# Needs ImageMagick (`magick`) and macOS's New York font.
set -euo pipefail
src=${1:?raw screenshot dir}
out=$(cd "$(dirname "$0")" && pwd)
serif=/System/Library/Fonts/NewYork.ttf
italic=/System/Library/Fonts/NewYorkItalic.ttf
sans=/System/Library/Fonts/SFNS.ttf
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

# A screenshot as a rounded "phone" with a hairline edge and a soft shadow, height $2.
frame() { # in out height
  local h=$3 w r
  w=$(( h * 1206 / 2622 )); r=$(( h * 60 / 1000 ))
  magick "$1" -resize "${w}x${h}!" \
    \( -size "${w}x${h}" xc:none -fill white -draw "roundrectangle 0,0 $((w-1)),$((h-1)) $r,$r" \) \
    -alpha set -compose DstIn -composite \
    \( -size "${w}x${h}" xc:none -fill none -stroke '#5a4632' -strokewidth 3 \
       -draw "roundrectangle 1,1 $((w-2)),$((h-2)) $r,$r" \) -compose Over -composite \
    \( +clone -background black -shadow 70x28+0+18 \) +swap -background none -layers merge +repage "$2"
}

# Framed screenshots for the README grid.
# Saved as 256-colour palette PNGs (~70% smaller; no visible loss at README size, #133).
for f in "$src"/*.png; do
  frame "$f" "$tmp/framed.png" 1000
  magick "$tmp/framed.png" -strip -colors 256 -define png:compression-level=9 "$out/$(basename "$f")"
done

# Hero banner: title on the left, three phones on the right, warm low light behind.
W=2400; H=1200
magick -size ${W}x${H} radial-gradient:'#3a2412'-'#000000' -resize ${W}x${H}! \
  \( -size ${W}x${H} gradient:'#00000000'-'#000000aa' \) -compose Over -composite "$tmp/bg.png"
frame "$src/browse.png" "$tmp/p1.png" 900
frame "$src/detail-negroni.png" "$tmp/p2.png" 1020
frame "$src/makeit.png" "$tmp/p3.png" 900
magick "$tmp/bg.png" \
  "$tmp/p1.png" -geometry +1140+170 -compose Over -composite \
  "$tmp/p3.png" -geometry +1840+170 -composite \
  "$tmp/p2.png" -geometry +1440+70 -composite \
  -font "$sans" -fill '#ff8a1f' -pointsize 34 -kerning 8 -annotate +150+430 'A COCKTAIL BOOK FOR iPHONE' \
  -font "$serif" -fill '#f3e9dc' -pointsize 150 -kerning 0 -annotate +140+600 'Bartenders' \
  -annotate +140+760 'Deal' \
  -font "$italic" -fill '#c9b8a3' -pointsize 50 -annotate +150+880 'The classics, poured right.' \
  -annotate +150+950 'Made for reading behind the bar.' \
  -quality 85 "$out/hero.jpg"
