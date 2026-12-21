import CatalogKit
import Foundation
import RecipeKit

/// How much a drink is made like another (journey 6): the anchor's defining bottles (spirits,
/// liqueurs, vermouth and wine; not juice, syrup or mixers) that it shares, weighted by how
/// telling each bottle is. Campari says more about a Negroni than gin does, because far fewer
/// drinks use it. A bottle from the same family (Aperol for Campari, dry for sweet vermouth)
/// earns part of the credit.
///
/// Taste search uses it next to taste distance, so "like a Negroni but lighter" leads with the
/// Americano and the Sbagliato, not with every bitter highball.
struct DrinkKinship: Sendable {
  private let keys: [RecipeID: Set<IngredientKey>]
  /// How telling a bottle is: its rarity across the recipes, squared to favour the rare ones.
  private let weight: [IngredientKey: Double]
  /// A bottle's family: its catalog category and subcategory ("amaro/aperitivo").
  private let family: [IngredientKey: String]

  static let familyCredit = 0.75
  private static let shelves: Set<IngredientShelf> = [.spirits, .liqueurs, .vermouthAndWine]

  init(
    recipes: [Recipe], graph: IngredientGraph = .bundled, catalog: Catalog? = CatalogData.bundled
  ) {
    var keys: [RecipeID: Set<IngredientKey>] = [:]
    var family: [IngredientKey: String] = [:]
    for recipe in recipes {
      var defining: Set<IngredientKey> = []
      for ingredient in recipe.mixIngredients {
        for key in graph.requirement(for: ingredient.name).keys {
          guard let info = graph.vocabulary.info(key), Self.shelves.contains(info.shelf)
          else { continue }
          defining.insert(key)
          if family[key] == nil, let item = info.items.first.flatMap({ catalog?.item($0) }) {
            family[key] = "\(item.category.rawValue)/\(item.subcategory)"
          }
        }
      }
      keys[recipe.id] = defining
    }
    var counts: [IngredientKey: Int] = [:]
    for set in keys.values { for key in set { counts[key, default: 0] += 1 } }
    let total = Double(max(recipes.count, 1))
    var weight: [IngredientKey: Double] = [:]
    for (key, count) in counts {
      let rarity = log(total / Double(count))
      weight[key] = rarity * rarity
    }
    self.keys = keys
    self.weight = weight
    self.family = family
  }

  /// 0 (nothing in common) to 1 (every defining bottle of `anchor` is in `id`).
  func kinship(of id: RecipeID, to anchor: RecipeID) -> Double {
    guard let defining = keys[anchor], let other = keys[id] else { return 0 }
    let total = defining.reduce(0) { $0 + (weight[$1] ?? 0) }
    guard total > 0 else { return 0 }
    let families = Set(other.compactMap { family[$0] })
    var shared = 0.0
    for key in defining {
      let value = weight[key] ?? 0
      if other.contains(key) {
        shared += value
      } else if let family = family[key], families.contains(family) {
        shared += Self.familyCredit * value
      }
    }
    return shared / total
  }

  /// What `kinship(of:to:)` weighs in a drink, as "key@family": the website's search does the same sum
  /// in the browser (`SiteCocktailsTests` exports it).
  func bottles(of id: RecipeID) -> [String] {
    (keys[id] ?? []).map { "\($0.rawValue)@\(family[$0] ?? "")" }.sorted()
  }

  /// Every drink's kinship to `anchor`, for `TasteQuery.rank(_:kinship:limit:)`.
  func kinships(to anchor: RecipeID) -> [RecipeID: Double] {
    var result: [RecipeID: Double] = [:]
    for id in keys.keys where id != anchor { result[id] = kinship(of: id, to: anchor) }
    return result
  }
}
