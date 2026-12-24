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
      preview: .book(title: title, recipes: recipes, volumeUnit: volumeUnit),
      plainText: "\(title)\n\n\(names)")
  }

  /// The sender's display name, if they set one.
  var sharedBy: String? { payload.sharedBy }

  var title: String { preview.title }

  /// Same content, same key, whenever it's shared: lets the app reuse a link it already made.
  var cacheKey: String {
    var stable = payload
    stable.sharedAt = .distantPast
    var data = (try? stable.encoded()) ?? Data()
    // A cached link includes its formatted pours, even when the import payload is identical.
    switch subject {
    case .recipe: data.append(contentsOf: plainText.utf8)
    case .book:
      let encoder = JSONEncoder()
      encoder.outputFormatting = .sortedKeys
      if let text = try? encoder.encode(preview) { data.append(text) }
    }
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
  /// A book's drinks in full, so someone without the app can make them from the page. Nil for a
  /// single recipe.
  var recipes: [SharePreviewText]?

  static func recipe(_ recipe: Recipe, volumeUnit: VolumeUnit) -> SharePreviewText {
    let quantities = RecipeQuantities(recipe, volumeUnit: volumeUnit)
    func line(_ ingredient: RecipeIngredient) -> String {
      let quantity = quantities[ingredient]
      let name =
        quantity.topUpGuide == nil
        ? quantity.line(for: ingredient.shownName())
        : String(
          localized: "Top up with \(RecipeFormatting.of(ingredient.shownName()))",
          comment: "Shared recipe's ingredient line: poured to fill the glass")
      return RecipeDetailText.note(ingredient, quantity: quantity).map { "\(name) (\($0))" } ?? name
    }
    // These three headings stay English, whatever the app's language: the share service finds the
    // Ingredients section by its heading (web/share-worker: drawings.ts, page.ts, seo.ts).
    var sections = [Section(heading: "Ingredients", lines: recipe.mixIngredients.map(line))]
    if !recipe.garnishes.isEmpty {
      sections.append(Section(heading: "Garnish", lines: recipe.garnishes.map(line)))
    }
    if !recipe.steps.isEmpty {
      sections.append(
        Section(heading: "Method", lines: recipe.shownPlainTextSteps(), numbered: true))
    }
    return SharePreviewText(
      title: recipe.name, subtitle: RecipeDetailText.eyebrow(recipe),
      description: recipe.shownSummary(), sections: sections)
  }

  static func book(title: String, recipes: [Recipe], volumeUnit: VolumeUnit) -> SharePreviewText {
    SharePreviewText(
      title: title, subtitle: ShareText.count(recipes.count),
      description: ShareText.nameList(recipes.map(\.name)),
      sections: [
        Section(
          heading: String(localized: "Recipes", comment: "Shared Favorites page: list of drinks"),
          lines: recipes.map { "\($0.name) · \(RecipeFormatting.participle($0.technique))" })
      ],
      recipes: recipes.map { .recipe($0, volumeUnit: volumeUnit) })
  }
}

/// Words for sharing.
enum ShareText {
  /// "Hugo's Favorites", or "Favorite Cocktails" without a name.
  static func bookTitle(by name: String?) -> String {
    guard let name = SharePayload.displayName(name) else {
      return String(localized: "Favorite Cocktails", comment: "Title of shared Favorites")
    }
    return String(localized: "\(name)’s Favorites", comment: "Title of someone's shared Favorites")
  }

  /// "Shared by Hugo", or "Shared with you".
  static func sharedBy(_ name: String?) -> String {
    SharePayload.displayName(name).map { String(localized: "Shared by \($0)") }
      ?? String(localized: "Shared with you")
  }

  static func count(_ count: Int) -> String {
    String(localized: "\(count) cocktails", comment: "How many drinks shared Favorites hold")
  }

  /// "Negroni, Mojito, Mai Tai and 4 more"
  static func nameList(_ names: [String], limit: Int = 5) -> String {
    guard names.count > limit else { return names.formatted(.list(type: .and)) }
    let head = names.prefix(limit).joined(separator: ", ")
    return String(
      localized: "\(head) and \(names.count - limit) more",
      comment: "Drinks in shared Favorites: the first few names, then how many others")
  }
}
