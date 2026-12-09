#!/usr/bin/env bash
# Render Assets/AppIcon.icon in every iOS appearance with Icon Composer's ictool, plus a preview strip.
# Usage: tools/art/render-icon.sh [out-dir]   (default docs/screenshots/issue-8)
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
out="${1:-$root/docs/screenshots/issue-8}"; mkdir -p "$out"
ictool="$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool"
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
renditions=(Default Dark TintedLight TintedDark ClearLight ClearDark)
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
cells=""
for r in "${renditions[@]}"; do
  "$ictool" "$root/Assets/AppIcon.icon" --export-image --output-file "$tmp/$r.png" \
    --platform iOS --rendition "$r" --width 256 --height 256 --scale 2 >/dev/null
  cells+="<figure><img src=\"$r.png\"><figcaption>$r</figcaption></figure>"
done
cat > "$tmp/strip.html" <<HTML
<html><body style="margin:0;padding:32px;display:flex;gap:28px;background:linear-gradient(135deg,#3a3a3c,#8e8e93);font:600 20px -apple-system">
<style>figure{margin:0;text-align:center;color:#fff}img{width:256px;height:256px;display:block}</style>$cells</body></html>
HTML
"$chrome" --headless=new --screenshot="$out/app-icon.png" --window-size=1740,340 --hide-scrollbars \
  --allow-file-access-from-files "file://$tmp/strip.html" >/dev/null 2>&1
echo "wrote $out/app-icon.png"
