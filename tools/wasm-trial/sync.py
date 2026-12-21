#!/usr/bin/env python3
"""Copies the renderer's own source files into Sources/PlateWasm/Generated for the WebAssembly
build, with the few edits that build needs. Nothing in Packages/ changes: this is the trial's
stand-in for the package split phase 2 would do. Each edit must match exactly once, so a change
upstream that breaks one stops the build instead of drawing something else.

  sync.py full      Foundation as is (NSRegularExpression, ICU)
  sync.py slim      FoundationEssentials only, with the small matcher in Shims/Slim
  sync.py core      no Foundation and no Codable: Shims/Core reads the JSON
  sync.py embedded  the same sources as core, for Embedded Swift
"""
import os, pathlib, re, shutil, sys

variant = sys.argv[1]
here = pathlib.Path(__file__).parent
# PLATE_PACKAGES: another checkout's Packages folder, to try a branch's drawing.
packages = pathlib.Path(os.environ.get("PLATE_PACKAGES") or here.parent.parent / "Packages")
plates = packages / "CocktailPlates/Sources/CocktailPlates"
recipes = packages / "RecipeKit/Sources/RecipeKit"
out = here / "Sources/PlateWasm/Generated"
shutil.rmtree(out, ignore_errors=True)
out.mkdir(parents=True)

files = (
    sorted((plates / "Model").glob("*.swift"))
    + sorted((plates / "Styles").glob("*.swift"))
    + sorted((plates / "Recipe").glob("*.swift"))
    + [plates / "Render/PlateScene.swift", plates / "Render/SVGWriter.swift"]
    + [plates / "PlateRenderer.swift", plates / "RisoPreparation.swift"]
    + sorted((recipes / "Model").glob("*.swift"))
    + [recipes / "Sharing/SharePayload.swift"]
)


def once(text, old, new, name):
    if text.count(old) != 1:
        sys.exit(f"{name}: expected one match, found {text.count(old)}: {old[:60]!r}")
    return text.replace(old, new)


def cut(text, start, end, name):
    """Drops everything from `start` up to `end` (kept)."""
    a = text.index(start)
    return text[:a] + text[text.index(end, a):]


def drop_from(text, end):
    return text[text.index(end):]


def drop_block(text, header):
    """Removes each declaration whose first line matches `header`, up to its closing brace."""
    while m := re.search(header, text, re.M):
        i = text.index("{", m.end() - 1)
        depth, j = 0, i
        while True:
            depth += {"{": 1, "}": -1}.get(text[j], 0)
            j += 1
            if depth == 0:
                break
        text = text[:m.start()] + text[j:]
    return text


def without_codable(s):
    s = drop_block(s, r"^extension \w+: Codable \{")
    s = drop_block(s, r"^  public init\(from decoder[^{]*\{")
    s = drop_block(s, r"^  public func encode\(to encoder[^{]*\{")
    s = drop_block(s, r"^ *(private )?(enum|struct) \w+: (String, )?CodingKey \{")
    s = re.sub(r"\bCodable, ", "", s)
    s = re.sub(r", Codable\b", "", s)
    return re.sub(r"\bURL\?", "String?", s)


small = variant in ("slim", "core", "embedded")
bare = variant in ("core", "embedded")

for f in files:
    s, n = f.read_text(), f.name
    if n == "PlateRenderer.swift":  # only the CGImage half goes
        s = cut(s, "  /// The plate as an image, `request.pixelWidth` wide.", "  /// The plate as SVG", n)
    if n == "RisoPreparation.swift":  # layers for the Make it animation; the plates use its ice chips
        s = "import Foundation\n" + drop_from(s, "public struct RisoIceChip")
    if n == "SharePayload.swift":  # only the origin a recipe can carry
        m = re.search(r"public struct ShareOrigin.*?\n}\n", s, re.S)
        s = "import Foundation\n" + m.group(0)
    if n == "RisoPreparation.swift" and small:
        s = s.replace("public ", "")
    if n == "SVGWriter.swift" and small:  # CGFloat is Double's overload here
        s = cut(s, "    var o = \"\"\n    o.reserveCapacity(d.commands.count * 14)", "  /// Two decimals, like", n)
        s = once(s, "static func pathData(_ d: PathData) -> String {\n",
                 "static func pathData(_ d: PathData) -> String {\n    fastPathData(d.commands)\n  }\n\n", n)
        s = once(s, """return scene.screen
      ? o.replacingOccurrences(of: "mix-blend-mode:multiply", with: "mix-blend-mode:screen") : o""", "return o", n)
        s = once(s, '    var o = ""\n    o.reserveCapacity(64 * 1024)', '    screenInk = scene.screen\n    var o = ""\n    o.reserveCapacity(64 * 1024)', n)
        s = once(s, """o += " style=\\"mix-blend-mode:multiply\\"\"""",
                 """o += screenInk ? " style=\\"mix-blend-mode:screen\\"" : " style=\\"mix-blend-mode:multiply\\"\"""", n)
        s = re.sub(r"\n  static func (f2|num)\(_ v: CGFloat\).*\n", "\n", s)
    if n in ("RisoStyle.swift", "EngravedStyle.swift"):  # the trimmed card (Shims/Common/WebCard.swift)
        s = once(s, "case .card: CGRect(x: 0, y: 0, width: w, height: h)",
                 "case .card: CGRect(x: 0, y: cut, width: w, height: h - cut)", n)
        if n == "RisoStyle.swift":
            s = once(s, "  let sil = silhouette(v, g), rs", "  let cut = webCardCut(m, v, margin: 22)\n  let sil = silhouette(v, g), rs", n)
            s = once(s, """  if card {
    o.append(
      .group(
        [
          .text("Nº \"""", """  if card && !webCard {
    o.append(
      .group(
        [
          .text("Nº \"""", n)
        else:
            s = once(s, "h: 286 - inset)\n", "h: 286 - inset)\n  let cut = webCardCut(m, v, margin: 28)\n", n)
            s = once(s, "y: 10.5, width: w - 21, height: h - 21)", "y: 10.5 + cut, width: w - 21, height: h - 21 - cut)", n)
            s = once(s, "y: 13.5, width: w - 27, height: h - 27)", "y: 13.5 + cut, width: w - 27, height: h - 27 - cut)", n)
    s = re.sub(r"^import (CoreGraphics|RecipeKit)\n", "", s, flags=re.M)
    if small:
        libs = "import WASILibc\n" if bare else "import FoundationEssentials\nimport WASILibc\n"
        s = re.sub(r"^import Foundation\n", libs, s, flags=re.M)
        if bare:
            s = without_codable(s)
            # Embedded Swift has no key paths: `\.name` as an argument becomes a closure.
            s = re.sub(r"(?<=[ (])\\((?:\.\w+)+)(?=[,)])", r"{ $0\1 }", s)
            if n == "SharedDrawing.swift":  # returning it as labelled tuples is a dynamic cast
                s = once(s, "fills: [([P2], Double)] = []", "fills: [(poly: [P2], k: Double)] = []", n)
                # The same for functions that return their list `out`.
                s = re.sub(r"(-> (\[\(\w+: [^\n]*\)\])\s*\{\n(?:(?!\nfunc ).)*?  var out): \[\([^\n]*?\)\] = ",
                           r"\1: \2 = ", s, flags=re.S)
        if n == "PlateSpec+Recipe.swift":
            s = cut(s, "/// A compiled regular expression, cached", "private let clearColor", n)
            s = once(s, """e.element.name.replacingOccurrences(
        of: "^fresh ", with: "", options: [.regularExpression, .caseInsensitive])""",
                     "e.element.name.droppingFresh", n)
            s = once(s, 'String(format: "%03d", $0)', "threeDigits($0)", n)
            s = once(s, 'let token = try! NSRegularExpression(pattern: "\\\\{(\\\\d+):")\n', "", n)
            s = once(s, """let idx = token.matches(in: st, range: NSRange(st.startIndex..., in: st)).compactMap {
        Int(st[Range($0.range(at: 1), in: st)!])
      }""", "let idx = taggedIndices(st)", n)
        if n == "DrinkAppearance.swift":
            s = once(s, """separator.re.stringByReplacingMatches(
        in: step, range: NSRange(step.startIndex..., in: step), withTemplate: "\\n")""",
                     'separator.replacing(in: step, with: "\\n")', n)
            s = once(s, 'actions.components(separatedBy: "\\n")', 'actions.split(separator: "\\n").map(String.init)', n)
            s = once(s, "item.name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)",
                     "item.name.lowercased().trimmed", n)
            s = once(s, """let name = NSRegularExpression.escapedPattern(for: short)
            return text.range(of: #"\\b"# + name + #"\\b"#, options: .regularExpression) != nil""",
                     "return containsWord(short, in: text)", n)
    (out / n).write_text(s)

shims = [here / "Shims/Common"] + ([here / "Shims/Slim"] if small else []) + ([here / "Shims/Core"] if bare else [])
for d in shims:
    for f in d.glob("*.swift"):
        shutil.copy(f, out / f.name)
