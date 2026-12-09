#!/bin/bash
# gen.sh <name> <promptfile> : one Codex image into out/<name>.png
G="$(cd "$(dirname "$0")" && pwd)"
name="$1"; pf="$2"
mkdir -p "$G/work/$name"
cd "$G/work/$name"
{ echo "Use your image generation tool to create exactly one image, then save it as $name.png in the current directory. Use the attached images only as a style reference (painting technique, lighting, palette, background), not for content. Prompt:"; cat "$pf"; } > prompt.txt
codex exec -m gpt-5.6-sol --skip-git-repo-check -s workspace-write -C "$G/work/$name" \
  -i "$G/refs/negroni.jpg" -i "$G/refs/daiquiri.jpg" -i "$G/refs/mojito.jpg" -- "$(cat prompt.txt)" < /dev/null > log.txt 2>&1
f=$(ls "$G/work/$name"/*.png 2>/dev/null | head -1)
[ -n "$f" ] && cp "$f" "$G/out/$name.png" && echo "ok $name" || echo "FAIL $name"
