# tools/art

Asset pipeline for #8: cocktail illustrations and the app icon.

## Cocktail illustrations

> **Status:** 20 drinks are bundled; the full 102 run is cancelled (drinks will probably go procedural). Recipes without art show placeholder art via `Artwork.cocktail(recipe)`. The pipeline stays as is for one-off additions.

The style, prompts and generation scripts belong to the illustration style guide, [`docs/illustration-style.md`](../../docs/illustration-style.md) (#13). This pipeline reuses them as they are:

| Step | Owner |
|---|---|
| Master prompt + cocktail template | `docs/illustration-style/prompts/` (#13) |
| Fill the 5 slots, generate one image, check the edges | `docs/illustration-style/{fill-cocktail,generate,check-edges}.sh` (#13) |
| Slot values per recipe | here: `glassware.json` holds the guide's `{GLASS}`/`{ICE}` phrases per RecipeKit value, and `shots.json` holds `{LIQUID}`/`{GARNISH}` (and optional overrides) per recipe ID |
| Sources, manifest, app bundle | here: `generate.py` |

```sh
tools/art/generate.py print iba.negroni               # the full prompt, nothing generated
tools/art/generate.py gen iba.kir iba.zombie -j 4     # generate, edge-check, keep, bundle
tools/art/generate.py gen --missing -j 4              # every recipe without art
tools/art/generate.py gen iba.kir -n 2                # 2 candidates in artifacts/art/ (guide: pick the better)
tools/art/generate.py pick iba.kir artifacts/art/iba.kir-2.jpg
tools/art/generate.py bundle                          # re-encode all sources into the app
```

Outputs:

- `Assets/cocktails/<recipe id>.jpg`: the source images (generate.sh's JPEG) and `manifest.json` (recipe, glass, size, hash, bundled size, origin, edge-check result).
- `Packages/AppFeatures/Sources/AppFeatures/Resources/Cocktails.xcassets/<recipe id>.imageset`: the copy that ships. HEIC, at most 1024×1536, re-encoded until it is ≤ 200 KB.

In the app: `ArtworkView(.cocktail(recipe))` draws a recipe's art in any slot, framed per the guide (2:3 hero, a 1:1 card crop with its top edge at 22% of the height, wide cards centered on black). It falls back to placeholder art for the recipe's glass when there is no image yet. See `DesignSystem/Artwork/CocktailIllustration.swift`.

To add a drink: add the recipe in RecipeKit, add its line to `shots.json`, then run `tools/art/generate.py gen -n 2 <id>`, pick one and commit.

## App icon

`App/AppIcon-Painted.icon` (the Painted style's alternate icon) is an Icon Composer document: layered SVGs (a coupe glyph with ember liquid on a warm black gradient) + `icon.json`, with Liquid Glass and Default/Dark/Tinted/Clear appearances. Edit it in Icon Composer (Xcode ▸ Open Developer Tool) or by hand. The primary `App/AppIcon.icon` is the Riso one, drawn by `scripts/app-icons`.

`render-icon.sh [out-dir]` renders every appearance of `App/AppIcon.icon` with Icon Composer's `ictool` into a preview strip (`artifacts/art/app-icon.png` by default).
