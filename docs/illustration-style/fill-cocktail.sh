#!/usr/bin/env bash
# Print the cocktail subject prompt with its slots filled.
# Usage: fill-cocktail.sh "<drink>" "<glass>" "<liquid>" "<ice>" "<garnish>"
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
DRINK="$1" GLASS="$2" LIQUID="$3" ICE="$4" GARNISH="$5" python3 -I -c '
import os, sys
t = open(sys.argv[1]).read()
for k in ("DRINK", "GLASS", "LIQUID", "ICE", "GARNISH"):
    t = t.replace("{" + k + "}", os.environ[k])
sys.stdout.write(t)
' "$here/prompts/cocktail.txt"
