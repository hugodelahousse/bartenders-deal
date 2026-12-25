import Foundation

/// Recipe text in the reader's language (#247): the built-in recipes' summaries and steps, and the
/// words of ingredient lines ("Orange slice", "half"), from `recipes.<language>.json`.
///
/// The English recipe stays canonical. IDs, revisions, share payloads, bar matching, taste and the
/// art all read `Recipe`'s own fields, which never change language. Only what's shown goes through
/// here: `recipe.shownSummary`, `recipe.shownSteps`, `ingredient.shownName`, `ingredient.shownNote`.
/// A translation is used only for the revision it was written for, so an English recipe that
/// changed shows in English until its translation catches up (a seed test keeps them in step).
public struct RecipeTranslations: Sendable {
  public struct Entry: Codable, Hashable, Sendable {
    /// The English recipe's `revision` this translates.
    public var revision: Int
    /// The drink's name in this language, only where people there call it something else
    /// ("Negroni blanc" for the White Negroni). The English name stays searchable.
    public var name: String?
    public var summary: String?
    /// One per English step, with the same `{index:label}` tags (labels translated).
    public var steps: [String]?
    /// Names people use for the drink in this language, searched like `Recipe.aliases`.
    public var aliases: [String]?
  }

  struct File: Codable {
    var language: String
    /// English ingredient name, as recipes write it, to its translation.
    var ingredients: [String: String]
    /// English ingredient-line note ("half", "chilled") to its translation.
    var notes: [String: String]
    var recipes: [RecipeID: Entry]
  }

  /// The language this translates into; "en" when there is nothing to translate.
  public let language: String
  public let recipes: [RecipeID: Entry]
  let ingredients: [String: String]
  let notes: [String: String]
  /// English ingredient name, as recipes write it ("Fresh lime juice"), to its translation
  /// ("Jus de citron vert frais"): for reading text typed in this language back to English names.
  public let ingredientNames: [String: String]

  public static let english = RecipeTranslations(
    language: "en", recipes: [:], ingredients: [:], notes: [:])

  /// The language the app's interface is in (the first of the user's languages the app has), or
  /// the one `rendering` asks for.
  public static var current: RecipeTranslations { rendering ?? interface }

  private static let interface = load(language: Bundle.main.preferredLocalizations.first ?? "en")

  /// Text rendered for someone else than the app's user, in another language: the website's French
  /// cocktail pages (`SiteCocktailsTests`) bind it with `$rendering.withValue(_:operation:)`, and
  /// everything that reads `current` (recipe text, amounts in cl, plurals) follows it.
  @TaskLocal public static var rendering: RecipeTranslations?

  init(
    language: String, recipes: [RecipeID: Entry], ingredients: [String: String],
    notes: [String: String]
  ) {
    self.language = language
    self.recipes = recipes
    self.ingredientNames = ingredients
    self.ingredients = Self.folded(ingredients)
    self.notes = Self.folded(notes)
  }

  /// `recipes.<language>.json` from RecipeKit's resources, or `.english` when there's none.
  public static func load(language: String) -> RecipeTranslations {
    let code = String(language.prefix { $0 != "-" && $0 != "_" })
    guard code != "en",
      let url = Bundle.module.url(forResource: "recipes.\(code)", withExtension: "json"),
      let data = try? Data(contentsOf: url),
      let file = try? JSONDecoder().decode(File.self, from: data)
    else { return .english }
    return RecipeTranslations(
      language: file.language, recipes: file.recipes, ingredients: file.ingredients,
      notes: file.notes)
  }

  private static func folded(_ words: [String: String]) -> [String: String] {
    Dictionary(
      words.map { ($0.key.lowercased(), $0.value) }, uniquingKeysWith: { first, _ in first })
  }

  /// The translation of a recipe's current revision, if there is one.
  public func entry(for recipe: Recipe) -> Entry? {
    guard let entry = recipes[recipe.id], entry.revision == recipe.revision else { return nil }
    return entry
  }

  /// An ingredient name in this language; the name itself when it has no translation (a user's own
  /// "Grandma's cordial").
  public func ingredientName(_ name: String) -> String {
    ingredients[name.lowercased()] ?? name
  }

  public func note(_ note: String) -> String {
    notes[note.lowercased()] ?? note
  }
}

extension Recipe {
  /// The name to show: the one used in the interface's language, when it has its own.
  public func shownName(_ translations: RecipeTranslations = .current) -> String {
    translations.entry(for: self)?.name ?? name
  }

  /// The summary to show, in the interface's language when translated.
  public func shownSummary(_ translations: RecipeTranslations = .current) -> String {
    translations.entry(for: self)?.summary ?? summary
  }

  /// The steps to show, `{index:label}` tags included: translated only when every step is.
  public func shownSteps(_ translations: RecipeTranslations = .current) -> [String] {
    guard let steps = translations.entry(for: self)?.steps, steps.count == self.steps.count
    else { return self.steps }
    return steps
  }

  /// `shownSteps` as plain text, for share text and the Live Activity.
  public func shownPlainTextSteps(_ translations: RecipeTranslations = .current) -> [String] {
    shownSteps(translations).map { step in
      stepSegments(step).map {
        switch $0 {
        case .text(let text), .ingredient(_, let text): text
        }
      }.joined()
    }
  }

  /// Other names to search by: the aliases, then those used in the interface's language.
  public func searchAliases(_ translations: RecipeTranslations = .current) -> [String] {
    (aliases ?? []) + (translations.entry(for: self)?.aliases ?? [])
  }

  /// Every name to find the drink by: the one shown, its own when that differs, then
  /// `searchAliases`.
  public func searchNames(_ translations: RecipeTranslations = .current) -> [String] {
    let shown = shownName(translations)
    return [shown] + (shown == name ? [] : [name]) + searchAliases(translations)
  }
}

extension RecipeIngredient {
  /// The name to show, in the interface's language when we know the ingredient.
  public func shownName(_ translations: RecipeTranslations = .current) -> String {
    translations.ingredientName(name)
  }

  public func shownNote(_ translations: RecipeTranslations = .current) -> String? {
    note.map { translations.note($0) }
  }
}
