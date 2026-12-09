#!/usr/bin/env bash
# Generates the hand-painted texture kit for the 3D drinks (#46) with Codex image generation.
# Usage: tools/drink3d/gen-textures.sh <out-dir> [name...]   (default: all)
# Each texture is a flat, front-on swatch that fills the frame. Grayscale ones are tinted per drink
# in the shader. Review the results, then copy the keepers into
# Packages/AppFeatures/Sources/AppFeatures/Resources/Drink3D/.
set -euo pipefail
out="$(mkdir -p "$1" && cd "$1" && pwd)"; shift
common="Hand-painted texture swatch for a stylized 3D game, painted in gouache and oil like the textures of a mature hand-painted animated film. Square, flat and front-on, filling the ENTIRE frame edge to edge: no object outline, no border, no vignette, no frame, no shadow, no perspective, no text, no watermark. Confident, broad, directional brush strokes with visible dry-brush edges and slight hue shifts; calm areas between the strokes. Not a photo, not noise, not a uniform pattern of small dabs, no canvas texture."
declare -a names prompts
names+=(liquid);  prompts+=("$common Subject: the side of a translucent liquid in a glass, painted as a wash in GRAYSCALE ONLY (pure value, no hue at all). Top 15% is a light value band (the lit surface line); below it, broad vertical and slightly diagonal brush strokes of mid gray with a few lighter streaks where light passes through; the value darkens gradually, in painted steps, to a deep charcoal at the bottom edge. The left and right edges must match so it can wrap around a cylinder.")
names+=(ice);     prompts+=("$common Subject: one face of a clear ice cube, painted: pale cool blue-gray, aged ivory and faint violet planes, a few long diagonal strokes for internal fractures, one crisp warm ivory highlight stroke running along the top edge and one along the left edge, slightly darker toward the bottom-right corner.")
names+=(peel);    prompts+=("$common Subject: the zest side of an orange peel, painted: saturated warm orange with deeper burnt-orange strokes and a few pale peach highlight strokes, tiny round pore marks suggested by sparse darker dabs only in places, strokes running horizontally.")
names+=(strokes); prompts+=("$common Subject: on a PURE BLACK background, exactly three bold vertical highlight brush strokes in warm ivory white, side by side with black gaps between them: the left one wide (about 18% of the width), the middle one narrow, the right one thin and fainter. Each stroke runs from about 5% to 95% of the height, tapering with ragged dry-brush ends at top and bottom. Nothing else in the image.")
names+=(rim);     prompts+=("$common Subject: on a PURE BLACK background, one long horizontal brush stroke in warm ivory white across the full width at the vertical center, about 12% of the image height thick, with dry-brush breaks and gaps along its length, slightly thicker in the middle third and fading out in places. Nothing else in the image.")
want=("$@"); [ ${#want[@]} -eq 0 ] && want=("${names[@]}")
for i in "${!names[@]}"; do
  name="${names[$i]}"
  [[ " ${want[*]} " == *" $name "* ]] || continue
  (
    codex exec -m "${CODEX_MODEL:-gpt-5.6-sol}" --skip-git-repo-check -s workspace-write -C "$out" \
      "Use your image generation tool to create exactly one square image from the prompt between the markers. Pass the prompt to the tool verbatim. Then save the result as $name.jpg in the current directory (if the tool writes a PNG elsewhere, convert it with: sips -s format jpeg -s formatOptions 88 <png> --out $name.jpg). Do not write any other files.
=== PROMPT ===
${prompts[$i]}
=== END ===" > "$out/$name.log" 2>&1
    test -f "$out/$name.jpg" && echo "ok $name" || echo "FAILED $name (see $out/$name.log)"
  ) &
done
wait
