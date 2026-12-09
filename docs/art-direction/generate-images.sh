#!/usr/bin/env bash
# Regenerate the sample illustrations + icon concepts for one direction (a|b|c|d) with Codex image gen.
# Usage: docs/art-direction/generate-images.sh a
set -euo pipefail
dir="$(cd "$(dirname "$0")" && pwd)/assets"
d="$1"
section=$(awk -v d="$(echo "$d" | tr a-z A-Z)" '/^## /{p=($2==d)} p' "$dir/prompts.md")
shared=$(sed -n '3,5p' "$dir/prompts.md")
codex exec -m "${CODEX_MODEL:-gpt-5.6-sol}" --skip-git-repo-check -s workspace-write -C "$dir" "Use your image generation tool to create each image listed below, one image per bullet, and save each one into the current directory under exactly the filename given at the start of the bullet (copy it from wherever the tool writes it; keep PNG, then convert with `sips -s format jpeg -s formatOptions 85 X.png --out X.jpg` and delete the PNG). Generate them one at a time. Do not write any other files.

$shared

$section"
