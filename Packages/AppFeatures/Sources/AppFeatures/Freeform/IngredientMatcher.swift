import CatalogKit
import Foundation

/// Matches a scribbled ingredient name to a known one: "rye" → "Rye whiskey",
/// "angostura" → "Angostura bitters", "simple" → "Simple syrup". Known names are the catalog's
/// items and the recipe-line names each item covers, plus any extra names (the library's lines).
struct IngredientMatcher: Sendable {
  struct Match: Equatable, Sendable {
    var name: String
    var catalogItemID: CatalogItemID?
    /// Another known name fit just as well ("vermouth": sweet or dry?).
    var isAmbiguous = false
  }

  private struct Candidate: Sendable {
    var name: String
    var words: [String]
    var itemID: CatalogItemID?
  }

  private let candidates: [Candidate]

  init(catalog: Catalog?, extraNames: [String] = []) {
    var seen = Set<String>()
    var candidates: [Candidate] = []
    func add(_ name: String, _ id: CatalogItemID?) {
      let key = Self.fold(name)
      // "Bourbon or rye whiskey" lines would match either spirit; they are never what was meant.
      guard !key.contains(" or "), seen.insert(key).inserted else { return }
      candidates.append(Candidate(name: name, words: Self.words(name), itemID: id))
    }
    for item in catalog?.items ?? [] {
      add(item.name, item.id)
      for line in item.ingredients { add(line, item.id) }
    }
    for name in extraNames { add(name, nil) }
    self.candidates = candidates
  }

  /// The best known name for `text`, or `nil` when nothing fits. Every word of `text` must
  /// appear in the known name (or vice versa); the closest-sized name wins.
  func match(_ text: String) -> Match? {
    let words = Self.words(text).filter { !Self.filler.contains($0) }
    guard !words.isEmpty else { return nil }
    let key = words.joined(separator: " ")
    if let exact = candidates.first(where: { $0.words.joined(separator: " ") == key }) {
      return Match(name: exact.name, catalogItemID: exact.itemID)
    }
    var best: (candidate: Candidate, score: Int)?
    var tied = false
    for candidate in candidates {
      let score: Int
      if words.allSatisfy({ word in candidate.words.contains { Self.same(word, $0) } }) {
        // "rye" in "Rye whiskey": fewer extra words is better.
        score = 100 - (candidate.words.count - words.count) * 10
      } else if candidate.words.count >= 2,
        candidate.words.allSatisfy({ word in words.contains { Self.same(word, $0) } })
      {
        // "Lime juice" in "freshly squeezed lime juice": longer known names are more specific.
        score = 50 + candidate.words.count * 5 - (words.count - candidate.words.count)
      } else {
        continue
      }
      if let current = best, score == current.score, candidate.itemID != current.candidate.itemID {
        tied = true
      } else if score > (best?.score ?? .min) {
        best = (candidate, score)
        tied = false
      }
    }
    return best.map {
      Match(name: $0.candidate.name, catalogItemID: $0.candidate.itemID, isAmbiguous: tied)
    }
  }

  /// Words that say nothing about which ingredient it is.
  private static let filler: Set<String> = ["fresh", "freshly", "squeezed", "good", "quality"]

  private static func same(_ a: String, _ b: String) -> Bool {
    a == b || singular(a) == singular(b)
  }

  private static func singular(_ word: String) -> String {
    if word.hasSuffix("ies") { return String(word.dropLast(3)) + "y" }
    if word.hasSuffix("es"), word.count > 4,
      ["ch", "sh", "ss"].contains(String(word.dropLast(2).suffix(2)))
    {
      return String(word.dropLast(2))
    }
    if word.hasSuffix("s"), !word.hasSuffix("ss"), word.count > 3 { return String(word.dropLast()) }
    return word
  }

  static func fold(_ text: String) -> String {
    text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
  }

  static func words(_ text: String) -> [String] {
    fold(text).replacingOccurrences(of: "'s", with: "s")
      .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
      .map(String.init)
  }
}
