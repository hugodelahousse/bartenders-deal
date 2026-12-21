# Drinks on the web

    recipe JSON → plate.wasm (the app's renderer, Swift) → a drawing → raster.wasm (Rust) → PNG

- `plate.ts` loads the app's renderer: a recipe to SVG, or to a list of numbers for the rasteriser.
  Built from `Packages/PlateWasm`.
- `pictures.ts` lays out what the site shows: a drink in a square, a link preview with its name and
  measures, a row of drinks. It runs in a Worker, Node or a browser.
- `raster/` draws those numbers and the lettering, and writes a 256-colour PNG, on black for link
  previews and on nothing for drinks alone. The drawings are for dark pages: on a light one the glass
  hardly shows. It only knows what the riso drawings on black use, and refuses anything else. `raster/fonts.py` makes its typefaces from
  the app's font files.

`scripts/plate-wasm` builds both `.wasm` files. They're committed, so running or deploying the site
needs neither toolchain.

`version` in `pictures.ts` is a hash of every picture and part of their addresses, so pictures can be
cached for good. When a drawing changes, the test fails and prints the new version.

`draw.ts` is for `WebAssemblyTests` in CocktailPlates, which checks the drawings are the app's.
