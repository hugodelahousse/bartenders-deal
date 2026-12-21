#!/bin/bash
# js/sheet.sh <out.png> <drink.style.layout>...: the app, Chrome and WebKit side by side, one row each.
out="$1"; shift; files=()
for n in "$@"; do
  files+=(-label "iPhone app (native)" "build/native/png/iba.$n.png"
    -label "Chrome, SVG from WebAssembly" "build/shots/iba.$n.chrome.png"
    -label "WebKit (Safari), SVG from WebAssembly" "build/shots/iba.$n.webkit.png")
done
magick montage -font /System/Library/Fonts/Helvetica.ttc -pointsize 18 -fill white -background '#444' \
  "${files[@]}" -tile 3x -geometry 450x+8+8 "$out"
