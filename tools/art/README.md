# tools/art

Asset pipeline for #8: cocktail illustrations and the app icon.

## Cocktail illustrations

`generate.py` builds one prompt per RecipeKit recipe and runs Codex image generation (`codex exec`, model `$CODEX_MODEL`, default `gpt-5.6-sol`).

| File | What it holds |
|---|---|
| `prompt-template.txt` | The style's master prompt with `{placeholders}`. **Style-pending** until #13 lands `docs/illustration-style.md`; the script refuses to generate while the `STYLE-PENDING` marker is there. |
| `glassware.json` | One description per RecipeKit `glass` and `ice` value, so the same glass looks the same in every image. |
| `shots.json` | Per-drink subject line keyed by recipe ID: liquid color/clarity/foam, plus optional `garnish`, `glass`, `iceText`, `notes` overrides. |

Output: `Assets/cocktails/<recipe id>.jpg` (1024×1536, JPEG q80) and `Assets/cocktails/manifest.json` (id, name, glass, size, hash, model, prompt hash). IDs match RecipeKit (`iba.negroni`, …).

Consistency: `iba.negroni` is the series master. It is generated first, then attached as a reference image to every other generation.

```sh
tools/art/generate.py --print iba.negroni           # show the prompt only
tools/art/generate.py iba.negroni iba.last-word     # specific drinks
tools/art/generate.py --missing -j 4                # everything without an image
tools/art/generate.py --all -j 4                    # regenerate everything
tools/art/generate.py --manifest                    # rebuild manifest.json only
```

Recipes are read from `Packages/RecipeKit/Sources/RecipeKit/Resources/iba-cocktails.json` if present, otherwise from git ref `$RECIPES_REF` (default `origin/issue-3-data-model`), or `--recipes PATH`.

To add a drink: add the recipe in RecipeKit, add its line to `shots.json`, run `tools/art/generate.py <id>`.

## App icon

`Assets/AppIcon.icon` is an Icon Composer document (layered SVGs + `icon.json`; Liquid Glass, with Default/Dark/Tinted/Clear appearances). Edit it in Icon Composer (Xcode ▸ Open Developer Tool) or by hand.

`render-icon.sh [out-dir]` renders every appearance with Icon Composer's `ictool` into a preview strip (`docs/screenshots/issue-8/app-icon.png` by default).
