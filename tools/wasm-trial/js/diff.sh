#!/bin/bash
# Mean and share of visibly different pixels (over 10%) between the app's image and each browser's.
for f in build/shots/*.png; do
  base="$(basename "$f" .png)"; who="${base##*.}"; n="${base%.*}"
  case "$n" in *.list) continue ;; esac
  mean="$(magick "build/native/png/$n.png" "$f" -alpha off -compare -metric MAE -format '%[distortion]' info:)"
  bad="$(magick "build/native/png/$n.png" "$f" -alpha off -compose difference -composite -colorspace gray -threshold 10% -format '%[fx:100*mean]' info:)"
  echo "$who $n $mean $bad"
done | awk '{m[$1]+=$3; b[$1]+=$4; c[$1]++; if ($4>x[$1]) {x[$1]=$4; w[$1]=$2}} END {for (k in m) printf "%s mean error %.2f%%, pixels off by >10%%: %.2f%% (worst %.1f%% %s)\n", k, 100*m[k]/c[k], b[k]/c[k], x[k], w[k]}'
