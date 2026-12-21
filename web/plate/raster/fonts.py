"""The two faces the pictures are lettered in, as outlines for src/text.rs to include:

    uv run --with fonttools --with brotli --with uharfbuzz fonts.py ../../../Packages/CocktailPlates/Sources/CocktailPlates/Resources/Fonts

Run it only when a font file changes. Writes condensed.bin and mono.bin, little-endian:
  u16 units per em, u16 cap height, u16 glyphs, u16 kerning pairs, u32 outline words
  glyphs, by code point:  u16 code point, u16 advance, u32 outline's first word
  pairs, by both:         u16 left, u16 right, i16 adjustment, u16 0
  outlines:               i16s: 1 x y (move), 2 x y (line), 3 cx cy x y (curve), 0 (end)
"""
import io, struct, sys
import uharfbuzz as hb
from fontTools.pens.basePen import BasePen, decomposeQuadraticSegment
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

fonts = sys.argv[1]


class Outline(BasePen):
    def __init__(self, glyphs):
        super().__init__(glyphs)
        self.words = []

    def add(self, op, *points):
        self.words += [op] + [round(v) for p in points for v in p]

    def _moveTo(self, p):
        self.add(1, p)

    def _lineTo(self, p):
        self.add(2, p)

    def _qCurveToOne(self, c, p):
        self.add(3, c, p)

    def _closePath(self):
        pass


def load(name, weight):
    font = TTFont(f"{fonts}/{name}.woff2")
    if "fvar" in font:
        font = instancer.instantiateVariableFont(font, {"wght": weight})
    font.flavor = None
    data = io.BytesIO()
    font.save(data)
    return font, hb.Font(hb.Face(data.getvalue()))


def advances(shaper, text):
    b = hb.Buffer()
    b.add_str(text)
    b.guess_segment_properties()
    hb.shape(shaper, b, {"liga": False, "clig": False, "calt": False})
    return [p.x_advance for p in b.glyph_positions]


for face, name, weight, kerned in [
    ("condensed", "BigShouldersDisplay-800", 800, True),
    ("mono", "IBMPlexMono-400", 400, False),
]:
    glyphs, pairs, words, units, cap = {}, {}, [], 0, 0
    for subset in ["latin", "latin-ext"]:  # the app looks in the same order
        font, shaper = load(f"{name}-{subset}", weight)
        units, cap = font["head"].unitsPerEm, font["OS/2"].sCapHeight
        glyph_set, mine = font.getGlyphSet(), []
        for code, glyph in sorted(font.getBestCmap().items()):
            # 0xFFFF: nothing above fits the table, or is in these fonts but a few symbols.
            if code in glyphs or code < 32 or code > 0xFFFF:
                continue
            pen = Outline(glyph_set)
            glyph_set[glyph].draw(pen)
            glyphs[code] = (font["hmtx"][glyph][0], len(words))
            words += pen.words + [0]
            mine.append(code)
        # Titles and measures are set in capitals, so only they are kerned.
        if kerned:
            caps = [c for c in mine if chr(c).upper() == chr(c)]
            for a in caps:
                for b in caps:
                    k = advances(shaper, chr(a) + chr(b))
                    if len(k) == 2 and k[0] != glyphs[a][0]:
                        pairs[(a, b)] = k[0] - glyphs[a][0]
    out = struct.pack("<HHHHI", units, cap, len(glyphs), len(pairs), len(words))
    for code in sorted(glyphs):
        out += struct.pack("<HHI", code, *glyphs[code])
    for (a, b) in sorted(pairs):
        out += struct.pack("<HHhH", a, b, pairs[(a, b)], 0)
    out += struct.pack(f"<{len(words)}h", *words)
    open(f"src/{face}.bin", "wb").write(out)
    print(f"{face}: {len(glyphs)} glyphs, {len(pairs)} pairs, {len(out) // 1000} KB")
