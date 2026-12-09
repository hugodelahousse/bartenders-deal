# Catalog 3D bottles

One pipeline makes both art formats for a CatalogKit item (`cat.<slug>`, see
`Packages/CatalogKit/Sources/CatalogKit/Resources/catalog.json`):

- `Assets/catalog-3d/<id>.usdz`: the RealityKit model. Each part has a painted texture with #13's
  warm/cool light baked in, so it looks painted from every angle.
- `Assets/catalog/<id>.jpg`: the 2D list/card image, 1024×1536. It's a painted pass over a Blender
  render of the same model.

Style source of truth: `docs/illustration-style.md`.

## Setup

- Blender 4.2 LTS. `build.sh` finds `blender` on `PATH` or in `/Applications/Blender.app`; set `BLENDER=...` to use
  another path.
- Python 3 with `numpy` (included with Blender).
- ImageMagick, for the edge check. On ImageMagick 6 (Linux, `convert` with no `magick`), put a shim on
  `PATH` that runs `identify` for `magick identify` and `convert` for everything else.
- An image model: Devin's built-in `generate_image` tool, or `docs/illustration-style/generate.sh` if
  Codex is logged in.

## One item, end to end

Example: `cat.rum.white`. Do steps 1–3 by hand; the rest are commands.

1. **Reference photos.** Web-search 2–3 photos of the real product named in the item's `references`
   (front-on, plus a side view if you can find one) and its retail dimensions (height × diameter).
   Save them to `artifacts/catalog-3d/refs/<id>-<n>.jpg` (gitignored), and add a row with the
   source URLs to `refs.md`.
2. **Model outline**, in `models.json`. Add `"<id>": {...}` in meters, with z up and the base at 0:
   - `profile`: the outer silhouette as `[height, radius]` points, base to lip, traced from the
     photo and scaled to the real height. It's lathed and smoothed, so 7–10 points are enough.
   - `glass` (RGB), `liquid` (`color`, `fill` 0–1, `opacity`, `density`), `label` (`z0`/`z1`, plus
     `arc` in degrees if it doesn't wrap all the way), and `closure` (`screw`, `cork`, `dasher` or
     `foil`, with `color`; `lid` for jars and tins, `none` for cans and eggs; `metal` 0–1 for plastic
     caps). Optional parts: `neck` label, `sleeve` (straw), `twine`/tag.
   - Non-glass items set `body`: `{"type": "opaque", "color", "rough", "metal"}` lathes `profile` as a
     solid with a closed top (tins, cans, eggs; `liquid` and `label` are optional), and
     `{"type": "carton", "width", "height", "gable", "fin", "color"}` builds a gable-top carton with
     no `profile`, whose `label` is a flat front panel (`z0`/`z1`, `width`). `frame` (meters, default
     0.17) is the minimum framed height, so very small items (egg, spice tin) aren't lost in the shot.
   - If the bottle is a stock shape, use `"style": "<name>"` from `_styles` and override only what
     differs. Copy the closest of the 8 samples.
3. **Label.** In `labels/prompts.json`, add `"<id>": {"size": "1024x1536" | "1536x1024" |
   "1024x1024", "refs": [...], "prompt": "..."}`. Start from a sample prompt. Pick the size from the
   label's aspect ratio (wrapped width : height). Generate it with the reference photo as input image and save it as
   `labels/<id>.jpg`, flat, front-on, filling the canvas, with real product names spelled exactly.
   Make 2 and keep the better one. Generic items (juices, syrups) get a plain painted label or tag
   with no brand.
4. **Build, bake, export:**
   ```sh
   tools/catalog-3d/build.sh cat.rum.white
   ```
   This builds the meshes, renders `artifacts/catalog-3d/renders/<id>.png`, bakes each part's light,
   then the warm/cool ramp, then a brush pass to 512 px (`artifacts/catalog-3d/paint-tex/`), and writes
   `Assets/catalog-3d/<id>.usdz`. No ids means all items in `models.json`. Use `--no-render` to skip the
   studio render, or `--no-usdz` to iterate on the render only.
5. **Check the USDZ from 3 angles:**
   ```sh
   blender -b --factory-startup --python tools/catalog-3d/preview.py -- cat.rum.white
   ```
   Look at `artifacts/catalog-3d/usdz-preview/<id>.{0,90,180}.png`. The label should read at 0°, the
   far side should fall into cool shadow, and no part should look washed out or white.
   `unzip -l Assets/catalog-3d/<id>.usdz` should list one `.usdc` and only `.jpg` textures, plus one
   `.png` for the glass.
   Blender's preview is only a proxy. RealityKit adds `emissiveColor` at full strength regardless of opacity,
   which is why `build.py` premultiplies see-through parts. If you change materials or the bake, re-check
   in RealityKit on macOS.
6. **Painted 2D pass.** Run the image model with the render as the input image. The prompt is
   `docs/illustration-style/prompts/master-short.txt` (change "No text, no logos" to "No new text or
   logos beyond the label") followed by `prompts/paint.txt`, with `{WORDS}` set to the label words in
   quotes and `{EXTRA}` to one line on glass and liquid. Use size 1024x1536 at high quality, make 2,
   and keep the one whose shape, label and text match the render. Save it as
   `artifacts/catalog-3d/paint/<id>.paint.png`, then:
   ```sh
   convert artifacts/catalog-3d/paint/<id>.paint.png -quality 85 Assets/catalog/<id>.jpg
   tools/catalog-art/generate.py manifest
   ```
7. **Edge check** (#13 rule 4: every edge falls off to black):
   ```sh
   docs/illustration-style/check-edges.sh Assets/catalog/<id>.jpg
   ```
8. **Commit** `models.json`, `refs.md`, `labels/prompts.json`, `labels/<id>.jpg`,
   `Assets/catalog-3d/<id>.usdz`, `Assets/catalog/<id>.jpg` and `Assets/catalog/manifest.json`. Don't
   commit anything under `artifacts/`.

Jars, tins, cans, cartons and eggs use `body` (step 2). Produce has no `models.json` entry yet; its 2D
art comes from `tools/catalog-art` (`prompts/object.txt`).

## Size limits

Per item, signed off by Bartenders Perf. `build.py`'s defaults produce these, so don't raise them without Perf sign-off.

| What | Limit |
|---|---|
| Baked textures | 512×512 per part, at most 6 parts. JPEG q88; only the glass is PNG (it needs alpha). |
| Source label | `labels/<id>.jpg`, longest side 1536 px or less, under 800 KB |
| USDZ | target ≤ 1.0 MB, hard limit 1.2 MB (samples are 0.74–0.96 MB) |
| Geometry | ≤ 15k triangles (`SEGMENTS = 36` around, `catmull` n=40 rings); samples are 7.8k–13.8k |
| 2D image | 1024×1536 JPEG q85, ≤ 400 KB |

At 512 px, a texture decodes to about 1 MB of GPU memory (RGBA8 plus mips), so one bottle uses about 6 MB.

App rules:
- Load USDZs lazily, one model at a time in a viewer, and keep them out of the main app bundle (On-Demand
  Resources, Background Assets or a remote fetch) so the `.app` stays well under the 200 MB cellular limit.
- Lists use the 2D JPEGs, never the models. Decode downsampled thumbnails off the main thread
  (`preparingThumbnail(of:)` / `CGImageSourceCreateThumbnailAtIndex`), because a full 1024×1536 decode is about 6 MB.

## Files

| Path | What |
|---|---|
| `build.py`, `build.sh` | builder (meshes, render, bake, USDZ) |
| `preview.py` | turntable of exported USDZs |
| `models.json` | per-item shape/material specs, plus `_styles` presets |
| `labels/prompts.json`, `labels/<id>.jpg` | editable label prompts and their output |
| `prompts/paint.txt` | painted-pass prompt |
| `refs.md` | reference photo sources |
| `textures/` | shared material textures (straw) |
