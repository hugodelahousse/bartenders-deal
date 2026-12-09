#!/usr/bin/env bash
# Check that illustrations fall off to black at the frame edges (rule 4), so they sit on the true-black UI.
# Prints the mean brightness (0-255) of the outer 4% band on each side and flags images over the limit.
# Usage: check-edges.sh [--max N] <image>...   (needs ImageMagick; default limit 20, i.e. about #141414)
set -euo pipefail
max=20
if [ "${1:-}" = "--max" ]; then max="$2"; shift 2; fi
status=0
for f in "$@"; do
  read -r w h < <(magick identify -format '%w %h\n' "$f" | head -1)
  bx=$((w / 25))
  by=$((h / 25))
  vals=""
  worst=0
  for g in "${w}x${by}+0+0" "${w}x${by}+0+$((h - by))" "${bx}x${h}+0+0" "${bx}x${h}+$((w - bx))+0"; do
    v=$(magick "$f" -colorspace Gray -crop "$g" +repage -format '%[fx:round(mean*255)]' info:)
    vals="$vals $v"
    [ "$v" -gt "$worst" ] && worst=$v
  done
  if [ "$worst" -gt "$max" ]; then verdict="FAIL"; status=1; else verdict="ok"; fi
  printf '%-4s top/bottom/left/right:%s  %s\n' "$verdict" "$vals" "$f"
done
exit $status
