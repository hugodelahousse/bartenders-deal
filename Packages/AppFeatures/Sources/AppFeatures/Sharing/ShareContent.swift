import CryptoKit
import Foundation
import RecipeKit

/// Something the user is about to share: the payload the recipient imports, the text the web page
/// shows, and what the link preview looks like.
struct ShareContent {
  enum Subject {
    case recipe(Recipe)
    case book(title: String, recipes: [Recipe])
  }

  let subject: Subject
  let payload: SharePayload
  let preview: SharePreviewText
  /// Plain text, for sharing without a link when the share service can't be reached.
  let plainText: String

  static func recipe(
    _ recipe: Recipe, sharedBy: String? = nil, volumeUnit: VolumeUnit, now: Date = .now
  ) -> ShareContent {
    ShareContent(
      subject: .recipe(recipe),
      payload: .recipe(recipe, sharedBy: sharedBy, sharedAt: now),
      preview: .recipe(recipe, volumeUnit: volumeUnit),
      plainText: RecipeDetailText.shareText(recipe, servings: 1, volumeUnit: volumeUnit))
  }

  /// Favorites, titled after the sender ("Hugo's Favorites").
  static func book(
    _ recipes: [Recipe], sharedBy: String? = nil, volumeUnit: VolumeUnit, now: Date = .now
  ) -> ShareContent {
    let payload = SharePayload.book(
      title: ShareText.bookTitle(by: sharedBy), recipes: recipes, sharedBy: sharedBy,
      sharedAt: now)
    let title = payload.book?.title ?? ShareText.bookTitle(by: nil)
    let names = recipes.map { "• \($0.name)" }.joined(separator: "\n")
    return ShareContent(
      subject: .book(title: title, recipes: recipes), payload: payload,
      preview: .book(title: title, recipes: recipes), plainText: "\(title)\n\n\(names)")
  }

  /// The sender's display name, if they set one.
  var sharedBy: String? { payload.sharedBy }

  var title: String { preview.title }

  /// Same content, same key, whenever it's shared: lets the app reuse a link it already made.
  var cacheKey: String {
    var stable = payload
    stable.sharedAt = .distantPast
    let data = (try? stable.encoded()) ?? Data()
    return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
  }
}

/// The share page's text (the Worker's `Preview`), formatted here so the web shows amounts
/// exactly like the app.
struct SharePreviewText: Codable, Hashable {
  struct Section: Codable, Hashable {
    var heading: String
    var lines: [String]
    var numbered = false
  }

  var title: String
  var subtitle: String
  var description: String
  var sections: [Section]

  static func recipe(_ recipe: Recipe, volumeUnit: VolumeUnit) -> SharePreviewText {
    func line(_ ingredient: RecipeIngredient) -> String {
      let quantity = ShareText.quantity(ingredient, volumeUnit: volumeUnit)
      let name = quantity.isEmpty ? ingredient.name : "\(quantity) \(ingredient.name)"
      return RecipeDetailText.note(ingredient).map { "\(name) (\($0))" } ?? name
    }
    var sections = [Section(heading: "Ingredients", lines: recipe.mixIngredients.map(line))]
    if !recipe.garnishes.isEmpty {
      sections.append(Section(heading: "Garnish", lines: recipe.garnishes.map(line)))
    }
    if !recipe.steps.isEmpty {
      sections.append(Section(heading: "Method", lines: recipe.plainTextSteps, numbered: true))
    }
    return SharePreviewText(
      title: recipe.name, subtitle: RecipeDetailText.eyebrow(recipe),
      description: recipe.summary, sections: sections)
  }

  static func book(title: String, recipes: [Recipe]) -> SharePreviewText {
    SharePreviewText(
      title: title, subtitle: ShareText.count(recipes.count),
      description: ShareText.nameList(recipes.map(\.name)),
      sections: [
        Section(
          heading: "Recipes",
          lines: recipes.map { "\($0.name) · \(RecipeFormatting.participle($0.technique))" })
      ])
  }
}

/// Words for sharing.
enum ShareText {
  /// "Hugo's Favorites", or "Favorite Cocktails" without a name.
  static func bookTitle(by name: String?) -> String {
    guard let name = SharePayload.displayName(name) else { return "Favorite Cocktails" }
    return "\(name)’s Favorites"
  }

  /// "Shared by Hugo", or "Shared with you".
  static func sharedBy(_ name: String?) -> String {
    SharePayload.displayName(name).map { "Shared by \($0)" } ?? "Shared with you"
  }

  static func count(_ count: Int) -> String { "\(count) \(count == 1 ? "cocktail" : "cocktails")" }

  /// "Negroni, Mojito, Mai Tai and 4 more"
  static func nameList(_ names: [String], limit: Int = 5) -> String {
    guard names.count > limit else { return names.formatted(.list(type: .and)) }
    return names.prefix(limit).joined(separator: ", ") + " and \(names.count - limit) more"
  }

  /// "30 ml", "2 dashes", "" for a garnish without an amount.
  static func quantity(_ ingredient: RecipeIngredient, volumeUnit: VolumeUnit) -> String {
    let q = IngredientQuantity(ingredient, servings: 1, volumeUnit: volumeUnit)
    return [q.quantity, q.unit].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
  }
}
