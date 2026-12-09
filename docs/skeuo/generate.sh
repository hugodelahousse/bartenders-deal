#!/usr/bin/env bash
# Generate one surface texture for the skeuomorphic exploration (#22).
# Usage: generate.sh <name> <portrait|landscape|square>
#   Reads prompts/<name>.txt, prepends prompts/surface-master.txt, writes textures/<name>.jpg.
#   Wraps ../illustration-style/generate.sh (Codex image generation, gpt-5.6-sol).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
name="$1"; shape="${2:-square}"
case "$shape" in
  portrait) size="1024x1536 (portrait, 2:3)" ;;
  landscape) size="1536x1024 (landscape, 3:2)" ;;
  *) size="1024x1024 (square)" ;;
esac
MASTER="$here/prompts/surface-master.txt" "$here/../illustration-style/generate.sh" \
  "$here/textures/$name.jpg" "$here/prompts/$name.txt" "SIZE. Generate at $size."
