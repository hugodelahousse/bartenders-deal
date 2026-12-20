# tools/catalog-art

> **Not shipped.** These paintings echo real products' labels (wordmarks, crests, trade dress), so the app doesn't bundle them (#182, App Store guideline 5.2.1): it draws catalog art procedurally (`Packages/CocktailPlates/Sources/CocktailPlates/Catalog`). Before shipping any painting again, make its label generic: no brand words, crests, copied label layouts or distinctive bottle shapes.

Bottle and ingredient art for the catalog (#23), one painting per CatalogKit item, in the #13 illustration style made skeuomorphic: embossed glass, paper labels, wax, foil, cork.

| Piece | What it is |
|---|---|
| `prompts/bottle.txt` | Subject template for bottled items. Relaxes #13's no-text rule for the bottle's own label only. |
| `prompts/object.txt` | Subject template for produce, eggs and pantry still lifes. No text. |
| `shots.json` | Slots per catalog item ID. `_bottles` holds the default bottle shape per category or subcategory, so each shelf has its own look (squat spirit bottles, apothecary liqueurs, dasher-capped bitters, juice flasks…). |
| `generate.py` | Fills the template, then runs #13's `generate.sh` and `check-edges.sh`. Writes `Assets/catalog/<id>.jpg` and `manifest.json`. |

```sh
tools/catalog-art/generate.py print cat.campari            # full prompt, nothing generated
tools/catalog-art/generate.py gen --missing -j 4           # every item without art
tools/catalog-art/generate.py gen cat.campari -n 2         # candidates in artifacts/catalog-art/
tools/catalog-art/generate.py pick cat.campari artifacts/catalog-art/cat.campari-2.jpg
tools/catalog-art/generate.py sheet                        # contact sheet in artifacts/catalog-art/
```

`words` is the only text allowed in the image: the real product name when the item has one (its first `references` entry, roughly), otherwise a generic word. Labels echo the real colors and layout, painted in the #13 style, not reproduced logos.

To add an item: add it to `catalog.json`, add its line to `shots.json`, then run `gen -n 2 <id>`, pick one, and commit.

`gen` and `pick` need the #13 scripts in `docs/illustration-style/` (PR #20).
