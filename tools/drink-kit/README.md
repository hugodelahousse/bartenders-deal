# Drink kit

The painted layers behind `PaintedDrinkView` (#46), in
`Packages/AppFeatures/Sources/AppFeatures/Resources/DrinkKit/`:

- `kit-<glass>-<ice>.jpg`: one oil painting per glass + ice combination. The drink was painted in a
  green key color and is stored turned to gray; `kit-<glass>-<ice>-liquid.png` is the mask of where
  the drink is. At runtime the gray is gradient-mapped to the recipe's color through the mask
  (`DrinkKit.composed`), with an optional floated or sunk second color.
- `kit-g-<garnish>.png`: garnish sprites (keyed off magenta), placed on the glass's anchors,
  relit to the scene's lamp and hue-shifted for lemon / lime / orange. Whatever part of a garnish
  falls inside the glass gets the glass and drink painted back over it.
- `kit.json`: per painting, the rim (left, right, height), the drink's surface (or the top of the ice)
  and the foot, in unit coordinates of the image (`anchors.json` here).

Regenerate (Codex image generation, see `prompts/`; style references are three of the cocktail
illustrations, converted to JPEG into `refs/` as negroni.jpg, daiquiri.jpg, mojito.jpg):

```sh
cd tools/drink-kit
ls prompts | sed 's/.txt$//' | xargs -P 6 -I{} ./gen.sh {} "$PWD/prompts/{}.txt"   # → out/
uv run --with pillow --with numpy python -I process.py out kit
python3 -c "import json; json.dump({'size':[768,1152],'bases':json.load(open('anchors.json'))}, open('kit/kit.json','w'), indent=1)"
cp kit/* ../../Packages/AppFeatures/Sources/AppFeatures/Resources/DrinkKit/
```

A new painting needs its anchors measured into `anchors.json`. Bump
`PaintedDrinkRenderer.kitVersion` whenever the kit changes, so cached bitmaps are repainted.
