#!/usr/bin/env bash
# Generate one illustration with Codex image generation.
# Usage: generate.sh <out.jpg> <prompt-file> [extra prompt text]
#   The prompt is: prompts/master.txt (or $MASTER, e.g. prompts/master-short.txt) + <prompt-file> (+ extra text).
#   Cocktails: render prompts/cocktail.txt with fill-cocktail.sh first (see ../illustration-style.md).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$1"; subject_file="$2"; extra="${3:-}"
mkdir -p "$(dirname "$out")"
out_abs="$(cd "$(dirname "$out")" && pwd)/$(basename "$out")"
prompt="$(cat "${MASTER:-$here/prompts/master.txt}")

$(cat "$subject_file")
$extra"
codex exec -m "${CODEX_MODEL:-gpt-5.6-sol}" --skip-git-repo-check -s workspace-write \
  -C "$(dirname "$out_abs")" \
  "Use your image generation tool to create exactly one image from the prompt between the markers. Pass the prompt to the tool verbatim. Then save the result as $(basename "$out_abs") in the current directory (if the tool writes a PNG elsewhere, convert it with: sips -s format jpeg -s formatOptions 85 <png> --out $(basename "$out_abs")). Do not write any other files.
=== PROMPT ===
$prompt
=== END ===" > "${out_abs%.*}.log" 2>&1
test -f "$out_abs" && echo "ok $out" || { echo "FAILED $out (see ${out_abs%.*}.log)"; exit 1; }
