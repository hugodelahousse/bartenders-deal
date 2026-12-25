import CatalogKit
import Foundation
import RecipeKit

/// Matches a scribbled ingredient name to a known one: "rye" → "Rye whiskey",
/// "angostura" → "Angostura bitters", "simple" → "Simple syrup". Known names are the catalog's
/// items and the recipe-line names each item covers, plus any extra names (the library's lines).
///
/// French names (#247) match too, always, and give the English name recipes store: "citron vert"
/// → "Lime", "jus de citron vert" → "Lime juice". They come from the catalog's and the recipes'
/// French translations.
struct IngredientMatcher: Sendable {
  struct Match: Equatable, Sendable {
    var name: String
    var catalogItemID: CatalogItemID?
    /// Another known name fit just as well ("vermouth": sweet or dry?).
    var isAmbiguous = false
    /// The wording that matched: `name`, or its French translation ("Citron vert" for "Lime").
    var matchedName: String
  }

  private struct Candidate: Sendable {
    var name: String
    var words: [String]
    var itemID: CatalogItemID?
    /// The words matched, when they aren't `name`'s (a translation).
    var written: String?
  }

  private let candidates: [Candidate]

  init(catalog: Catalog?, extraNames: [String] = []) {
    var seen = Set<String>()
    var candidates: [Candidate] = []
    func add(_ name: String, _ id: CatalogItemID?, writtenAs written: String? = nil) {
      let key = Self.nameWords(written ?? name).joined(separator: " ")
      // "Bourbon or rye whiskey" lines would match either spirit; they are never what was meant.
      guard !key.isEmpty, !Self.fold(written ?? name).contains(" or "),
        !Self.fold(written ?? name).contains(" ou "), seen.insert(key).inserted
      else { return }
      candidates.append(
        Candidate(name: name, words: Self.nameWords(written ?? name), itemID: id, written: written))
    }
    for item in catalog?.items ?? [] {
      add(item.name, item.id)
      for line in item.ingredients { add(line, item.id) }
    }
    for name in extraNames { add(name, nil) }
    // French: the catalog's item names, then the recipes' ingredient names.
    let french = Self.french
    for item in catalog?.items ?? [] {
      if let name = french.catalog?.itemName(item.id) { add(item.name, item.id, writtenAs: name) }
    }
    for (english, name) in french.recipes.ingredientNames.sorted(by: { $0.key < $1.key }) {
      let id = catalog?.items(forIngredient: english).first?.id
      add(english, id, writtenAs: name)
    }
    self.candidates = candidates
  }

  private static let french = (
    catalog: CatalogTranslations.load(language: "fr"),
    recipes: RecipeTranslations.load(language: "fr")
  )

  /// The best known name for `text`, or `nil` when nothing fits. Every word of `text` must
  /// appear in the known name (or vice versa); the closest-sized name wins.
  func match(_ text: String) -> Match? {
    if let match = matchWords(text) { return match }
    // "zeste de citron": no translation says it, but "lemon zest" is known.
    guard let english = Self.frenchToEnglish(text), var match = matchWords(english) else {
      return nil
    }
    match.matchedName = text
    return match
  }

  private func matchWords(_ text: String) -> Match? {
    let words = Self.nameWords(text).filter { !Self.filler.contains($0) }
    guard !words.isEmpty else { return nil }
    let key = words.joined(separator: " ")
    if let exact = candidates.first(where: { $0.words.joined(separator: " ") == key }) {
      return Match(
        name: exact.name, catalogItemID: exact.itemID, matchedName: exact.written ?? exact.name)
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
      Match(
        name: $0.candidate.name, catalogItemID: $0.candidate.itemID, isAmbiguous: tied,
        matchedName: $0.candidate.written ?? $0.candidate.name)
    }
  }

  /// A French garnish or fruit name word for word in English, the complement first as English
  /// puts it: "zeste de citron" → "lemon zest", "écorce d'orange" → "orange peel". `nil` unless
  /// every word is known.
  static func frenchToEnglish(_ text: String) -> String? {
    var phrase = " " + words(text).joined(separator: " ") + " "
    for (french, english) in frenchPhrases {
      phrase = phrase.replacingOccurrences(of: french, with: english)
    }
    let parts = phrase.split(separator: " ").map(String.init)
    let split = parts.firstIndex { $0 == "de" || $0 == "d" }
    let head = split.map { Array(parts[..<$0]) } ?? parts
    let tail = split.map { Array(parts[($0 + 1)...]) } ?? []
    let translated = (tail + head).map { frenchWords[$0] ?? ($0.contains("_") ? $0 : "") }
    guard !translated.isEmpty, !translated.contains("") else { return nil }
    return translated.joined(separator: " ").replacingOccurrences(of: "_", with: " ")
  }

  private static let frenchPhrases: [(String, String)] = [
    (" citron vert ", " lime_ "), (" citrons verts ", " lime_ "), (" blanc d oeuf ", " egg_white "),
  ]

  private static let frenchWords: [String: String] = [
    "zeste": "zest", "zestes": "zest", "ecorce": "peel", "rondelle": "wheel", "rondelles": "wheel",
    "tranche": "slice", "tranches": "slice", "quartier": "wedge", "quartiers": "wedge",
    "brin": "sprig", "brins": "sprig", "feuille": "leaf", "feuilles": "leaves",
    "citron": "lemon", "citrons": "lemon", "orange": "orange", "oranges": "orange",
    "pamplemousse": "grapefruit", "menthe": "mint", "basilic": "basil", "sucre": "sugar",
    "sel": "salt", "cerise": "cherry", "cerises": "cherries", "olive": "olive", "olives": "olives",
    "concombre": "cucumber", "ananas": "pineapple", "gingembre": "ginger", "twist": "twist",
    "lime_": "lime", "egg_white": "egg_white",
  ]

  /// Words that say nothing about which ingredient it is.
  private static let filler: Set<String> = [
    "fresh", "freshly", "squeezed", "good", "quality", "frais", "fraiche", "fraichement",
    "presse", "pressee", "bon", "bonne",
  ]

  /// French articles and prepositions inside names: "jus d'orange" is "jus orange", like "crème
  /// de cacao" is "creme cacao". Left out of every name, known or written.
  private static let function: Set<String> = [
    "de", "d", "du", "des", "la", "le", "les", "l", "a", "au", "aux",
  ]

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
      .replacingOccurrences(of: "œ", with: "oe").replacingOccurrences(of: "æ", with: "ae")
  }

  static func words(_ text: String) -> [String] {
    fold(text).replacingOccurrences(of: "'s", with: "s").replacingOccurrences(of: "’s", with: "s")
      .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
      .map(String.init)
  }

  /// `words` without French articles: what names are compared on.
  private static func nameWords(_ text: String) -> [String] {
    let all = words(text)
    let kept = all.filter { !function.contains($0) }
    return kept.isEmpty ? all : kept
  }
}
