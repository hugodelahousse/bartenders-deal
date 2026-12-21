import Foundation
import RecipeKit
import Testing

@testable import CocktailPlates

/// `Pattern` against `NSRegularExpression`, on the patterns the recipe mapping uses and the words
/// recipes are written in.
@Suite struct TextMatchingTests {
  /// Every `Pattern("…")` in the source, and the colour table's.
  private static func patterns() throws -> [String] {
    let folder = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "../../Sources/CocktailPlates/Recipe")
    var out: [String] = []
    for file in ["PlateSpec+Recipe.swift", "DrinkAppearance.swift"] {
      let text = try String(contentsOf: folder.appending(path: file), encoding: .utf8)
      out += text.matches(of: /#"(.*?)"#/).map { String($0.1) }
      out += text.matches(of: /(?:Pattern|has)\(\s*"(.*?)"/).map { unescaped($0.1) }
      out += text.matches(of: /\("([^"]*)", ("#|nil)/).map { unescaped($0.1) }
    }
    return Array(Set(out)).sorted()
  }

  private static func unescaped(_ s: Substring) -> String {
    s.replacingOccurrences(of: "\\\\", with: "\\")
  }

  @Test func matchesLikeNSRegularExpression() throws {
    let patterns = try Self.patterns()
    #expect(patterns.count > 60, "found only \(patterns.count) patterns in the source")
    var texts = Set(["", " ", "lime", "limes", "Don’t stir", "don't stir, then float the wine"])
    for seed in try Seeds.all() {
      texts.formUnion(seed.recipe.steps.map { $0.lowercased() })
      texts.formUnion(seed.recipe.ingredients.map(\.name))
    }
    // Decomposed accents, other scripts, digits, separators.
    texts.formUnion([
      "cre\u{301}me de mu\u{302}re", "crème de menthe blanche", "ラム と ライム juice", "сок lime",
      "٣ lime", "rum\u{a0}and lime", "a\u{200b}rum", "rum_punch", "egg-white", "🍋 lemon juice",
      "top with soda, then gently stir;float", "shake.\nstir",
    ])
    var wrong: [String] = []
    for p in patterns {
      for fold in [false, true] {
        let ours = Pattern(p, caseInsensitive: fold)
        let theirs = try NSRegularExpression(pattern: p, options: fold ? [.caseInsensitive] : [])
        for t in texts {
          // As the app calls it: names as written only when folding.
          let t = fold ? t : t.lowercased()
          let all = NSRange(t.startIndex..., in: t)
          let first = theirs.firstMatch(in: t, range: all).map {
            String(t[Range($0.range, in: t)!])
          }
          let subject = fold ? first?.lowercased() : first
          if ours.firstMatch(t) != subject || ours.test(t) != (first != nil) {
            wrong.append("\(p) in \(t.debugDescription)")
          }
          if !fold, let first, !first.isEmpty,
            ours.replacing(in: t, with: "|")
              != theirs.stringByReplacingMatches(in: t, range: all, withTemplate: "|")
          {
            wrong.append("replacing \(p) in \(t.debugDescription)")
          }
        }
      }
    }
    #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(10).joined(separator: "\n"))")
  }

  @Test func words() {
    #expect(containsWord("lime juice", in: "float the lime juice on top"))
    #expect(!containsWord("lime", in: "float the limes"))
    #expect(!containsWord("gin", in: "ginger beer, original"))
    #expect(containsWord("gin", in: "original gin"))
    #expect(!containsWord("", in: "gin"))
    #expect(taggedIndices("Pour {0:gin} and {12:lime}, {x:no} {3}") == [0, 12])
    #expect("\n gin\t".trimmed == "gin")
  }
}
