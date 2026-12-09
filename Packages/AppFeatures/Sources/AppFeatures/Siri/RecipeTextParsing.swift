import Foundation
import RecipeKit

/// Turns dictated or pasted recipe text into an editor draft, for "Add a cocktail" by voice.
///
/// #105's `RecipeDraftParser` is the real implementation; until it lands, `PlaceholderRecipeParser`
/// keeps every word of the dictation in the draft so nothing is lost before review.
protocol RecipeTextParsing: Sendable {
  @MainActor func draft(from text: String) async -> RecipeDraft
}

enum RecipeTextParsers {
  /// The parser the Siri intent uses.
  static let current: any RecipeTextParsing = PlaceholderRecipeParser()
}

/// Name from the first clause ("A Negroni: …" → "Negroni"), the whole dictation as the
/// description. Stand-in for #105's parser.
struct PlaceholderRecipeParser: RecipeTextParsing {
  func draft(from text: String) async -> RecipeDraft {
    var draft = RecipeDraft.new()
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    let head = trimmed.split(whereSeparator: { ":.,\n".contains($0) }).first.map(String.init) ?? ""
    let words = head.split(separator: " ")
    if (1...4).contains(words.count) {
      draft.name = SpokenName.titleCased(head)
    }
    draft.summary = trimmed
    return draft
  }
}

extension SpokenName {
  /// "a negroni" → "Negroni".
  static func titleCased(_ text: String) -> String {
    var words = text.split(separator: " ").map(String.init)
    if words.count > 1, ["a", "an", "the", "my"].contains(words[0].lowercased()) {
      words.removeFirst()
    }
    return words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
  }
}
