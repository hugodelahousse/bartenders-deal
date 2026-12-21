# uv run --with fonttools --with brotli tools/fonts.py: the plate faces as fixed-weight TTFs for
# resvg, which reads neither woff2 nor a weight axis that isn't pinned. Latin only.
import sys
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
src, out = sys.argv[1:]
for name, family, file, weight in [("mono", "IBM Plex Mono", "IBMPlexMono-400", 400), ("serif", "Cormorant Garamond", "CormorantGaramond-500italic", 500), ("condensed", "Big Shoulders Display", "BigShouldersDisplay-800", 800)]:
    f = TTFont(f"{src}/{file}-latin.woff2")
    f.flavor = None
    if "fvar" in f:
        f = instancer.instantiateVariableFont(f, {"wght": weight})
    f["OS/2"].usWeightClass = weight
    for r in list(f["name"].names):  # one plain family name for resvg to match
        if r.nameID in (16, 17, 21, 22):
            f["name"].removeNames(nameID=r.nameID)
    f["name"].setName(family, 1, 3, 1, 0x409)
    f.save(f"{out}/{name}.ttf")
    print(name, f["name"].getBestFamilyName(), f["OS/2"].usWeightClass)
