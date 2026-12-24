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
  private var risoShelves: [Shelf] = []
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

  /// How the current bar stands on one recipe, from the cached results; `nil` for recipes not in
  /// the library.
  func match(for id: RecipeID) -> BarMatch? {
    let bar = bar
    if let cachedMatches, cachedMatches.bar == bar { return cachedMatches.matches[id] }
    let matches = Dictionary(results.all.map { ($0.id, $0) }) { first, _ in first }
    cachedMatches = (bar, matches)
    return matches[id]
  }
  @ObservationIgnored private var cachedMatches:
    (bar: Set<IngredientKey>, matches: [RecipeID: BarMatch])?

  /// Every recipe's taste (journey 6's model), computed on first use and kept with `recipes`.
  var tastes: [RecipeID: Taste] {
    if let cachedTastes { return cachedTastes }
    let tastes = DrinkTaste.tastes(of: recipes, graph: matcher.graph)
    cachedTastes = tastes
    return tastes
  }
  @ObservationIgnored private var cachedTastes: [RecipeID: Taste]?

  /// `matches` best first for someone with `signals`: how near each is to what they like, then
  /// the quicker one. Day one, with nothing but the bar to go on, the drinks most like the rest of
  /// what the bar makes come first.
  func ranked(_ matches: [BarMatch], signals: [String: [TasteProfile.Signal]]) -> [BarMatch] {
    let key = RankingKey(ids: matches.map(\.id), signals: signals)
    if let cachedRanking, cachedRanking.key == key { return cachedRanking.matches }
    let tastes = tastes
    let profile = TasteProfile(signals: signals, tastes: tastes)
    let scored = matches.enumerated().map { offset, match in
      let affinity = tastes[match.id].map(profile.affinity) ?? 0
      // Affinity is continuous; minutes only break near-ties.
      return (match, (affinity * 10).rounded() / 10, Effort.minutes(match.recipe), offset)
    }
    let sorted = scored.sorted {
      $0.1 != $1.1 ? $0.1 > $1.1 : $0.2 != $1.2 ? $0.2 < $1.2 : $0.3 < $1.3
    }.map(\.0)
    let ranked = Self.varied(sorted, tastes: tastes)
    cachedRanking = (key, ranked)
    return ranked
  }

  /// The top of a ranking with some range: each of the first `count` picks is the best left
  /// after a penalty for tasting like the picks above it, so a bar full of sours doesn't open on
  /// six sours in a row. Past that, the plain order.
  static func varied(_ ranked: [BarMatch], tastes: [RecipeID: Taste], count: Int = 8)
    -> [BarMatch]
  {
    var remaining = ranked
    var picked: [BarMatch] = []
    while picked.count < count, !remaining.isEmpty {
      let total = Double(ranked.count)
      let best = remaining.indices.min { a, b in
        penalty(a, remaining, picked, tastes, total) < penalty(b, remaining, picked, tastes, total)
      }!
      picked.append(remaining.remove(at: best))
    }
    return picked + remaining
  }

  /// How far down the ranking the drink is (0…1), plus how alike it is to the nearest one already
  /// picked (the profile's closeness: 1 for the same taste, fading over about a third of the
  /// scale).
  private static func penalty(
    _ index: Int, _ remaining: [BarMatch], _ picked: [BarMatch], _ tastes: [RecipeID: Taste],
    _ total: Double
  ) -> Double {
    let position = Double(index) / total
    guard let taste = tastes[remaining[index].id] else { return position }
    let nearest = picked.compactMap { tastes[$0.id]?.distance(to: taste) }.min() ?? .infinity
    guard nearest.isFinite else { return position }
    return position + 1.5 * exp(-(nearest * nearest) / (2 * 0.35 * 0.35))
  }

  private struct RankingKey: Equatable {
    var ids: [RecipeID]
    var signals: [String: [TasteProfile.Signal]]
  }
  @ObservationIgnored private var cachedRanking: (key: RankingKey, matches: [BarMatch])?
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
    cachedTastes = nil
    cachedRanking = nil
    cachedMatches = nil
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

    // A renamed bottle still belongs in alphabetical order under its printed name.
    risoShelves = shelves.map { shelf in
      let keys = shelf.keys.sorted {
        shelfName($0, style: .riso).localizedStandardCompare(shelfName($1, style: .riso))
          == .orderedAscending
      }
      return Shelf(group: shelf.group, keys: keys)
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

  /// The catalog item whose page a bar row opens: of the key's items, the one named like it
  /// ("Passion fruit" for "Passion fruits", not the purée), else the first.
  func item(for key: IngredientKey) -> CatalogItem? {
    guard let catalog = CatalogData.bundled, let info = matcher.graph.vocabulary.info(key)
    else { return nil }
    let items = info.items.compactMap(catalog.item)
    func singular(_ name: String) -> String {
      let folded = BrowseItem.fold(name)
      return folded.hasSuffix("s") ? String(folded.dropLast()) : folded
    }
    return items.first { singular($0.name) == singular(info.name) } ?? items.first
  }

  func contains(_ key: IngredientKey) -> Bool { bar.contains(key) }

  func toggle(_ key: IngredientKey) {
    if bar.contains(key) { bar.remove(key) } else { bar.insert(key) }
  }

  /// Adds what you'd buy for a missing requirement ("Add soda water", limes for lime juice).
  func add(_ requirement: BarRequirement) { bar.insert(requirement.purchaseKey) }

  /// The shelf describes the bottle. Recipes, stored bar keys and scan results
  /// retain the specific product so changing styles never changes a match.
  private static let genericNames: [IngredientKey: String] = [
    "campari": String(
      localized: "Red bitter aperitif", comment: "Generic name of a branded bottle"),
    "aperol": String(localized: "Orange aperitif", comment: "Generic name of a branded bottle"),
    "cynar": String(localized: "Artichoke amaro", comment: "Generic name of a branded bottle"),
    "fernet-branca": String(localized: "Fernet", comment: "Generic name of a branded bottle"),
    "amaro-nonino": String(localized: "Grappa amaro", comment: "Generic name of a branded bottle"),
    "averna": String(localized: "Sicilian amaro", comment: "Generic name of a branded bottle"),
    "green-chartreuse": String(
      localized: "Green herbal liqueur", comment: "Generic name of a branded bottle"),
    "yellow-chartreuse": String(
      localized: "Yellow herbal liqueur", comment: "Generic name of a branded bottle"),
    "benedictine": String(
      localized: "Herbal honey liqueur", comment: "Generic name of a branded bottle"),
    "drambuie": String(
      localized: "Honey whisky liqueur", comment: "Generic name of a branded bottle"),
    "frangelico": String(
      localized: "Hazelnut liqueur", comment: "Generic name of a branded bottle"),
    "galliano": String(
      localized: "Vanilla & anise liqueur", comment: "Generic name of a branded bottle"),
    "pimms": String(localized: "Gin fruit cup", comment: "Generic name of a branded bottle"),
    "suze": String(localized: "Gentian aperitif", comment: "Generic name of a branded bottle"),
    "lillet-blanc": String(
      localized: "White aperitif wine", comment: "Generic name of a branded bottle"),
    "angostura": String(localized: "Aromatic bitters", comment: "Generic name of a branded bottle"),
    "peychauds": String(localized: "Creole bitters", comment: "Generic name of a branded bottle"),
    "donns-mix": String(
      localized: "Grapefruit & cinnamon mix", comment: "Generic name of a branded bottle"),
  ]

  func shelfName(_ key: IngredientKey, style: ArtStyle) -> String {
    if style == .riso, let generic = Self.genericNames[key] { return generic }
    return name(key)
  }

  func visibleShelves(style: ArtStyle) -> [Shelf] {
    let shelves = style == .riso ? risoShelves : self.shelves
    func folded(_ text: String) -> String {
      BrowseItem.fold(text).filter { $0 != "’" && $0 != "'" }
    }
    let words = folded(search).split(whereSeparator: \.isWhitespace)
    guard !words.isEmpty else { return shelves }
    return shelves.compactMap { shelf in
      let keys = shelf.keys.filter { key in
        var terms = [name(key)]
        if style == .riso {
          if let generic = Self.genericNames[key] { terms.append(generic) }
          if let info = matcher.graph.vocabulary.info(key) { terms += info.names }
        }
        let searchable = folded(terms.joined(separator: " "))
        return words.allSatisfy(searchable.contains)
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
