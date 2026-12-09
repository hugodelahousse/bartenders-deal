import Foundation
import Observation
import RecipeKit

/// State of the My Bar screen: what's in the bar (persisted on change), the picker's shelves, and
/// the drinks the bar makes. Results are recomputed when the bar changes, never per frame.
@MainActor
@Observable
final class MyBarModel {
  enum Pane: Hashable { case drinks, ingredients }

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

  var bar: Set<IngredientKey> {
    didSet {
      guard bar != oldValue else { return }
      results = matcher.results(for: recipes, bar: bar)
      save(bar)
    }
  }
  var pane: Pane
  var search = ""
  private(set) var results: BarResults

  @ObservationIgnored private var recipes: [Recipe]
  @ObservationIgnored private let save: (Set<IngredientKey>) -> Void

  /// - Parameter save: called with the new bar after every change (`BarStorage.save` in the app).
  init(
    recipes: [Recipe], bar: Set<IngredientKey> = [], pane: Pane = .drinks,
    matcher: BarMatcher = .init(), save: @escaping (Set<IngredientKey>) -> Void = { _ in }
  ) {
    self.recipes = recipes
    self.matcher = matcher
    self.bar = bar
    self.pane = pane
    self.save = save
    results = matcher.results(for: recipes, bar: bar)
    rebuildShelves()
  }

  /// Swaps in the library's current recipes (after the user adds, edits or deletes one).
  func update(recipes: [Recipe]) {
    guard recipes != self.recipes else { return }
    self.recipes = recipes
    results = matcher.results(for: recipes, bar: bar)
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
      for key in Set(required.flatMap { catalog.keys(forIngredient: $0.name) })
      where !catalog.isStaple(key) {
        usage[key, default: 0] += 1
      }
    }
    mostUsed = usage.sorted { $0.value != $1.value ? $0.value > $1.value : byName($0.key, $1.key) }
      .prefix(12).map(\.key)
  }

  func name(_ key: IngredientKey) -> String { matcher.catalog.displayName(of: key) }

  func contains(_ key: IngredientKey) -> Bool { bar.contains(key) }

  func toggle(_ key: IngredientKey) {
    if bar.contains(key) { bar.remove(key) } else { bar.insert(key) }
  }

  /// Adds the first key of a missing requirement ("Add soda water").
  func add(_ requirement: BarRequirement) { bar.insert(requirement.keys[0]) }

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

extension MyBarModel {
  /// The app's model: the bar stored on device, saved on every change.
  static func live(recipes: [Recipe]) -> MyBarModel {
    MyBarModel(recipes: recipes, bar: BarStorage.load(), save: BarStorage.save)
  }
}

/// The bar on device: a list of `IngredientKey` raw values in `UserDefaults`. Small (a few dozen
/// strings) and per device, so it doesn't need the recipe store.
enum BarStorage {
  static let key = "myBar.ingredients"

  static func load(from defaults: UserDefaults = .standard) -> Set<IngredientKey> {
    Set((defaults.stringArray(forKey: key) ?? []).map { IngredientKey($0) })
  }

  static func save(_ bar: Set<IngredientKey>) { save(bar, to: .standard) }

  static func save(_ bar: Set<IngredientKey>, to defaults: UserDefaults) {
    defaults.set(bar.map(\.rawValue).sorted(), forKey: key)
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
