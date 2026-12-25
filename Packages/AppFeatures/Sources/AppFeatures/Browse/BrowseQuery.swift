import Foundation
import RecipeKit

/// What the Browse screen is showing: a search text plus one set of selected values per facet.
///
/// Matching rules:
/// - Search is case- and diacritic-insensitive ("cachaca" finds "Cachaça"). Every word of the
///   query must appear in the recipe's name, in one of its aliases ("Aperol Spritz" finds the
///   Spritz) or in one of its ingredient names. Apostrophes and small words are ignored ("bees
///   knees", "gin and tonic"). Recipes whose name matches come first, then alias matches, then
///   ingredient-only matches; each group keeps the library order. `BrowseModel` reads the text as
///   a misspelling (`SearchSpelling`) only when nothing matches it.
/// - Within a facet, selected values are OR-ed (Gin or Rum); across facets they're AND-ed
///   (Gin or Rum, and Strong).
/// - `favoritesOnly` keeps only the user's favorites (`RecipeBook`); it's AND-ed with the rest.
/// - When `interpretation` is set (the text was a sentence the model turned into filters), the
///   text isn't keyword-matched; the interpretation's filters apply on top of the facets instead,
///   and better fits come first.
public struct BrowseQuery: Hashable, Sendable {
  public var text: String
  public var spirits: Set<BaseSpirit>
  /// IBA official cocktails or common classics. User recipes have their own "Mine" toggle.
  public var sources: Set<RecipeSource>
  public var categories: Set<IBACategory>
  public var flavors: Set<FlavorProfile>
  public var strengths: Set<Strength>
  /// Only the user's favorites.
  public var favoritesOnly = false
  /// Only the user's own recipes (written or remixed).
  public var onlyMine: Bool
  var interpretation: SearchInterpretation?

  public init(
    text: String = "", spirits: Set<BaseSpirit> = [], sources: Set<RecipeSource> = [],
    categories: Set<IBACategory> = [],
    flavors: Set<FlavorProfile> = [], strengths: Set<Strength> = [], onlyMine: Bool = false,
    favoritesOnly: Bool = false
  ) {
    self.text = text
    self.spirits = spirits
    self.sources = sources
    self.categories = categories
    self.flavors = flavors
    self.strengths = strengths
    self.onlyMine = onlyMine
    self.favoritesOnly = favoritesOnly
  }

  init(text: String, interpretation: SearchInterpretation) {
    self.init(text: text)
    self.interpretation = interpretation
  }

  public var hasFilters: Bool {
    favoritesOnly || onlyMine || !spirits.isEmpty || !sources.isEmpty || !categories.isEmpty
      || !flavors.isEmpty
      || !strengths.isEmpty
  }

  /// Favorites is the only thing narrowing the list (Mine counts as another filter), so an empty
  /// result means there are no favorites yet.
  var isOnlyFavorites: Bool {
    var rest = self
    rest.favoritesOnly = false
    return favoritesOnly && rest.isEmpty
  }

  public var isEmpty: Bool {
    !hasFilters && searchTerms.isEmpty && interpretation?.isEmpty != false
  }

  var searchTerms: [String] {
    guard interpretation == nil else { return [] }
    let words = BrowseItem.searchKey(text).split(whereSeparator: \.isWhitespace).map(String.init)
    let terms = words.filter { !Self.smallWords.contains($0) }
    return terms.isEmpty ? words : terms
  }

  /// Dropped from a search that has other words: "Gin and Tonic" is our "Gin & Tonic", and "gin
  /// et tonic" too.
  private static let smallWords: Set<String> = [
    "and", "&", "a", "an", "the", "et", "le", "la", "les", "un", "une", "au", "aux", "du", "des",
  ]

  /// The items that match, name matches first. `favorites` is the favorites' IDs, for `favoritesOnly`.
  /// `readings` replaces the search terms with what each may stand for (`SearchSpelling`).
  func apply(
    to items: [BrowseItem], favorites: Set<RecipeID> = [], readings: [[String]]? = nil
  ) -> [BrowseItem] {
    if let interpretation {
      let matched = items.filter {
        matchesFilters($0.recipe, favorites: favorites) && interpretation.matches($0)
      }
      let scored = matched.enumerated().map {
        (score: interpretation.score($1), index: $0, item: $1)
      }
      // Best fit first; equal scores keep library order.
      return scored.sorted { $0.score != $1.score ? $0.score > $1.score : $0.index < $1.index }
        .map(\.item)
    }
    let terms = readings ?? searchTerms.map { [$0] }
    var nameMatches: [BrowseItem] = []
    var aliasMatches: [BrowseItem] = []
    var ingredientMatches: [BrowseItem] = []
    for item in items where matchesFilters(item.recipe, favorites: favorites) {
      switch item.match(terms) {
      case .name: nameMatches.append(item)
      case .alias: aliasMatches.append(item)
      case .ingredient: ingredientMatches.append(item)
      case nil: break
      }
    }
    return nameMatches + aliasMatches + ingredientMatches
  }

  private func matchesFilters(_ recipe: Recipe, favorites: Set<RecipeID>) -> Bool {
    (!favoritesOnly || favorites.contains(recipe.id))
      && (!onlyMine || recipe.isUserRecipe)
      && (spirits.isEmpty || !spirits.isDisjoint(with: recipe.tags.baseSpirits))
      && (sources.isEmpty || sources.contains(recipe.source))
      && (categories.isEmpty || recipe.ibaCategory.map(categories.contains) == true)
      && (flavors.isEmpty || !flavors.isDisjoint(with: recipe.tags.flavors))
      && (strengths.isEmpty || strengths.contains(recipe.tags.strength))
  }
}

/// A recipe with its search keys folded once, so filtering 1000 rows per keystroke stays cheap.
struct BrowseItem: Identifiable, Sendable {
  let recipe: Recipe
  private let foldedName: String
  /// `Recipe.searchNames` after the name shown: its English name when it shows another, its
  /// aliases, then those used in the interface's language.
  private let aliases: [String]
  private let foldedAliases: [String]
  private let foldedIngredients: [String]
  private let translations: RecipeTranslations

  var id: RecipeID { recipe.id }
  /// Made when a card shows, not for every row up front.
  var artwork: Artwork { .recipe(recipe) }

  init(_ recipe: Recipe) { self.init(recipe, translations: .current) }

  /// Searched by the names it goes by in `translations`' language too ("Café irlandais"), and by
  /// its ingredients' names there ("citron vert").
  init(_ recipe: Recipe, translations: RecipeTranslations) {
    self.recipe = recipe
    self.translations = translations
    foldedName = Self.searchKey(recipe.shownName(translations))
    aliases = Array(recipe.searchNames(translations).dropFirst())
    foldedAliases = aliases.map(Self.searchKey)
    var ingredients = recipe.ingredients.map { Self.searchKey($0.name) }
    for ingredient in recipe.ingredients {
      let shown = Self.searchKey(ingredient.shownName(translations))
      if !ingredients.contains(shown) { ingredients.append(shown) }
    }
    foldedIngredients = ingredients
  }

  enum Match: Equatable {
    case name
    /// The query named the drink by this other name ("Aperol Spritz").
    case alias(String)
    case ingredient
  }

  /// Every term in the name → `.name`; every term in one ingredient →
  /// `.ingredient`; every term in one alias → `.alias`; every term in the name or some ingredient → `.ingredient`.
  func match(_ terms: [String]) -> Match? { match(terms.map { [$0] }) }

  /// Same, when each term may stand for any of several words.
  func match(_ terms: [[String]]) -> Match? {
    func has(_ readings: [String], in text: String) -> Bool {
      readings.contains(where: text.contains)
    }
    if terms.allSatisfy({ has($0, in: foldedName) }) { return .name }
    // One ingredient ("vodka") is an ingredient search, not half of "Vodka Mule".
    if foldedIngredients.contains(where: { name in terms.allSatisfy { has($0, in: name) } }) {
      return .ingredient
    }
    if let index = foldedAliases.firstIndex(where: { name in
      terms.allSatisfy { has($0, in: name) }
    }) {
      return .alias(aliases[index])
    }
    let all = terms.allSatisfy { term in
      has(term, in: foldedName) || foldedIngredients.contains { has(term, in: $0) }
    }
    return all ? .ingredient : nil
  }

  /// The terms are the drink's whole name, or one of its aliases.
  func isNamed(_ terms: [String]) -> Bool { isNamed(terms.map { [$0] }) }

  /// Same, when each term may stand for any of several words.
  func isNamed(_ terms: [[String]]) -> Bool {
    recipe.searchNames(translations).contains { name in
      let words = BrowseQuery(text: name).searchTerms
      return words.count == terms.count && zip(terms, words).allSatisfy { $0.contains($1) }
    }
  }

  /// Every word of its names and ingredients, folded.
  var searchWords: Set<String> {
    Set(
      ([foldedName] + foldedAliases + foldedIngredients).flatMap {
        $0.split { !$0.isLetter && !$0.isNumber }.map(String.init)
      })
  }

  /// Some ingredient name contains `term` (already folded).
  func hasIngredient(_ term: String) -> Bool {
    let term = Self.searchKey(term)
    return foldedIngredients.contains { $0.contains(term) }
  }

  /// `fold` without apostrophes, which people rarely type (and iOS types as ’).
  static func searchKey(_ text: String) -> String {
    fold(text).filter { $0 != "'" && $0 != "’" }
  }

  static func fold(_ text: String) -> String {
    text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
  }
}

/// A filter dimension shown as one chip on the Browse screen.
enum BrowseFacet: String, CaseIterable, Identifiable, Sendable {
  case spirit, source, category, flavor, strength

  var id: String { rawValue }

  var title: String {
    switch self {
    case .spirit: String(localized: "Spirit", comment: "Filter chip on Browse: base spirit")
    case .source: String(localized: "Source", comment: "Filter chip on Browse: IBA or classic")
    case .category: String(localized: "Category", comment: "Filter chip on Browse: IBA category")
    case .flavor: String(localized: "Flavor", comment: "Filter chip on Browse: flavor profile")
    case .strength:
      String(localized: "Strength", comment: "Filter chip on Browse: how alcoholic a drink is")
    }
  }

  /// The options worth offering: values that occur in `recipes`, in the model's order.
  func options(in recipes: [Recipe]) -> [BrowseFilterValue] {
    switch self {
    case .spirit:
      let used = Set(recipes.flatMap(\.tags.baseSpirits))
      return BaseSpirit.allCases.filter(used.contains).map { .spirit($0) }
    case .source:
      let used = Set(recipes.map(\.source))
      return BrowseFilterValue.sources.filter(used.contains).map { .source($0) }
    case .category:
      let used = Set(recipes.compactMap(\.ibaCategory))
      return IBACategory.allCases.filter(used.contains).map { .category($0) }
    case .flavor:
      let used = Set(recipes.flatMap(\.tags.flavors))
      return FlavorProfile.allCases.filter(used.contains).map { .flavor($0) }
    case .strength:
      let used = Set(recipes.map(\.tags.strength))
      return Strength.allCases.filter(used.contains).map { .strength($0) }
    }
  }
}

/// One selectable value of a facet.
enum BrowseFilterValue: Hashable, Sendable {
  case spirit(BaseSpirit)
  case source(RecipeSource)
  case category(IBACategory)
  case flavor(FlavorProfile)
  case strength(Strength)

  var title: String {
    switch self {
    case .spirit(let spirit): RecipeFormatting.name(spirit)
    case .source(let source): RecipeFormatting.name(source)
    case .category(let category): category.displayName
    case .flavor(let flavor): RecipeFormatting.name(flavor)
    case .strength(let strength): Self.title(strength)
    }
  }

  /// A strength as a filter value or chip ("Light", "Medium", "Strong").
  static func title(_ strength: Strength) -> String {
    switch strength {
    case .light: String(localized: "Light", comment: "Strength filter value: low-alcohol drinks")
    case .medium: String(localized: "Medium", comment: "Strength filter value: medium alcohol")
    case .strong: String(localized: "Strong", comment: "Strength filter value: boozy drinks")
    }
  }

  /// Sources the Source facet offers, in order. `.user` is the separate "Mine" chip.
  static let sources: [RecipeSource] = [.iba, .classic]
}

extension BrowseQuery {
  func selection(_ facet: BrowseFacet) -> [BrowseFilterValue] {
    switch facet {
    case .spirit: BaseSpirit.allCases.filter(spirits.contains).map { .spirit($0) }
    case .source: BrowseFilterValue.sources.filter(sources.contains).map { .source($0) }
    case .category: IBACategory.allCases.filter(categories.contains).map { .category($0) }
    case .flavor: FlavorProfile.allCases.filter(flavors.contains).map { .flavor($0) }
    case .strength: Strength.allCases.filter(strengths.contains).map { .strength($0) }
    }
  }

  func contains(_ value: BrowseFilterValue) -> Bool {
    switch value {
    case .spirit(let v): spirits.contains(v)
    case .source(let v): sources.contains(v)
    case .category(let v): categories.contains(v)
    case .flavor(let v): flavors.contains(v)
    case .strength(let v): strengths.contains(v)
    }
  }

  mutating func toggle(_ value: BrowseFilterValue) {
    switch value {
    case .spirit(let v): spirits.formSymmetricDifference([v])
    case .source(let v): sources.formSymmetricDifference([v])
    case .category(let v): categories.formSymmetricDifference([v])
    case .flavor(let v): flavors.formSymmetricDifference([v])
    case .strength(let v): strengths.formSymmetricDifference([v])
    }
  }

  mutating func clear(_ facet: BrowseFacet) {
    switch facet {
    case .spirit: spirits = []
    case .source: sources = []
    case .category: categories = []
    case .flavor: flavors = []
    case .strength: strengths = []
    }
  }

  mutating func clearFilters() {
    favoritesOnly = false
    BrowseFacet.allCases.forEach { clear($0) }
    onlyMine = false
  }
}
