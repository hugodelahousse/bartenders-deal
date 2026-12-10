import CatalogKit
import Foundation
import Observation
import RecipeKit

/// Shared inventory for Recipes and Ingredients: what's in the bar, the picker's shelves, and
/// the drinks the bar makes. Results are recomputed when the bar changes, never per frame.
@MainActor
@Observable
final class MyBarModel {
  struct Shelf: Identifiable {
    let group: IngredientGroup
    let keys: [IngredientKey]
    var id: IngredientGroup { group }
  }

  let matcher: BarMatcher
  /// Every ingredient the recipes use, by group, sorted by name.
  private(set) var shelves: [Shelf] = []
  /// The ingredients the most recipes need, for one-tap stocking.
  private(set) var mostUsed: [IngredientKey] = []

  /// The user's bars; the screen shows and edits the current one.
  let bars: BarStore
  /// What's in the current bar. Setting it edits the current bar (and saves).
  var bar: Set<IngredientKey> {
    get { bars.currentIngredients }
    set { bars.currentIngredients = newValue }
  }
  var search = ""

  /// Drinks the current bar makes. Recomputed when the bar changes (an edit or a switch), never
  /// per frame.
  var results: BarResults {
    let bar = bar
    if let cached, cached.bar == bar { return cached.results }
    let results = index.results(for: bar)
    cached = (bar, results)
    return results
  }

  @ObservationIgnored private var cached: (bar: Set<IngredientKey>, results: BarResults)?
  /// Observed, so a library change (a user recipe added or edited) refreshes `results`.
  private(set) var recipes: [Recipe]
  /// The recipes prepared for matching; rebuilt with `recipes`.
  @ObservationIgnored private(set) var index: BarIndex

  init(
    recipes: [Recipe], bars: BarStore, matcher: BarMatcher = .init()
  ) {
    self.recipes = recipes
    self.matcher = matcher
    self.bars = bars
    index = matcher.index(recipes)
    rebuildShelves()
  }

  /// Swaps in the library's current recipes (after the user adds, edits or deletes one).
  func update(recipes: [Recipe]) {
    guard recipes != self.recipes else { return }
    self.recipes = recipes
    index = matcher.index(recipes)
    cached = nil
    rebuildShelves()
  }

  private func rebuildShelves() {
    let catalog = matcher.catalog
    let byName = { (a: IngredientKey, b: IngredientKey) in
      catalog.displayName(of: a).localizedStandardCompare(catalog.displayName(of: b))
        == .orderedAscending
    }
    let grouped = Dictionary(grouping: catalog.keys(in: recipes), by: catalog.group(of:))
    shelves = IngredientGroup.allCases.compactMap { group in
      grouped[group].map { Shelf(group: group, keys: $0.sorted(by: byName)) }
    }

    var usage: [IngredientKey: Int] = [:]
    for recipe in recipes {
      let required = recipe.ingredients.filter { !$0.isGarnish && !$0.isOptional }
      let keys = required.flatMap { catalog.keys(forIngredient: $0.name) }.map(catalog.purchaseKey)
      for key in Set(keys) where !catalog.isStaple(key) {
        usage[key, default: 0] += 1
      }
    }
    mostUsed = usage.sorted { $0.value != $1.value ? $0.value > $1.value : byName($0.key, $1.key) }
      .prefix(12).map(\.key)
  }

  /// One bar holding `bar`: the single-bar screen, for routes and tests.
  convenience init(
    recipes: [Recipe], bar: Set<IngredientKey> = [],
    matcher: BarMatcher = .init()
  ) {
    self.init(recipes: recipes, bars: BarStore(home: bar), matcher: matcher)
  }

  /// How many recipes `bar` can make as written (for the bars manager's rows).
  func canMakeCount(_ bar: Set<IngredientKey>) -> Int {
    if bar == self.bar { return results.canMake.count }
    return index.makeableCount(for: bar)
  }

  /// What adding `keys` to the current bar would unlock.
  func improvements(adding keys: Set<IngredientKey>) -> [BarIndex.Improvement] {
    index.improvements(adding: keys, to: bar)
  }

  func name(_ key: IngredientKey) -> String { matcher.catalog.displayName(of: key) }

  func contains(_ key: IngredientKey) -> Bool { bar.contains(key) }

  func toggle(_ key: IngredientKey) {
    if bar.contains(key) { bar.remove(key) } else { bar.insert(key) }
  }

  /// Adds what you'd buy for a missing requirement ("Add soda water", limes for lime juice).
  func add(_ requirement: BarRequirement) { bar.insert(requirement.purchaseKey) }

  /// Shelves narrowed to ingredients whose name contains every search word.
  var visibleShelves: [Shelf] {
    let words = BrowseItem.fold(search).split(whereSeparator: \.isWhitespace)
    guard !words.isEmpty else { return shelves }
    return shelves.compactMap { shelf in
      let keys = shelf.keys.filter { key in
        let name = BrowseItem.fold(name(key))
        return words.allSatisfy(name.contains)
      }
      return keys.isEmpty ? nil : Shelf(group: shelf.group, keys: keys)
    }
  }
}

extension Set<IngredientKey> {
  /// A typical home bar: a few base spirits, the Negroni trio, citrus, sugar, bitters, soda.
  static let homeBar: Self = [
    "gin", "vodka", "white-rum", "bourbon", "campari", "sweet-vermouth", "dry-vermouth",
    "orange-liqueur", "angostura", "sugar", "lemon", "lime", "orange", "mint", "eggs",
  ]

  /// A bar that makes a good share of the IBA list.
  static let wellStocked: Self = homeBar.union([
    "tequila", "rye", "cognac", "dark-rum", "maraschino", "aperol", "soda-water", "ginger-beer",
    "sparkling-wine", "cream", "coffee", "coffee-liqueur", "pineapple-juice", "cranberry-juice",
    "grenadine", "honey", "orange-bitters", "absinthe", "green-chartreuse", "orgeat", "cherries",
    "nutmeg", "orange-juice", "cola", "salt", "grapefruit-juice", "creme-de-cassis",
  ])
}
