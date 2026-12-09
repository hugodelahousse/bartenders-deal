import Foundation
import RecipeKit

/// The identity of something you can keep in your bar: one key per bottle, fruit or staple, shared
/// by every recipe line that it satisfies ("London dry gin" and "Gin" are both `gin`).
///
/// Keys are what My Bar persists, so a catalog must keep them stable. When CatalogKit (#23) lands,
/// its item IDs (`cat.gin.london-dry`) become keys and stored bars get migrated once.
struct IngredientKey: RawRepresentable, Hashable, Comparable, Codable, Sendable {
  let rawValue: String

  init(rawValue: String) { self.rawValue = rawValue }
  init(_ rawValue: String) { self.rawValue = rawValue }

  static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

extension IngredientKey: ExpressibleByStringLiteral {
  init(stringLiteral value: String) { self.init(value) }
}

/// The shelves of the My Bar picker, in display order.
enum IngredientGroup: String, CaseIterable, Identifiable, Sendable {
  case spirits, liqueurs, vermouthAndWine, bitters, syrups, juiceAndFresh, mixers, dairyAndEgg
  case other

  var id: Self { self }

  var title: String {
    switch self {
    case .spirits: "Spirits"
    case .liqueurs: "Liqueurs"
    case .vermouthAndWine: "Vermouth & wine"
    case .bitters: "Bitters"
    case .syrups: "Syrups & sugar"
    case .juiceAndFresh: "Juice & fresh"
    case .mixers: "Mixers"
    case .dairyAndEgg: "Dairy & egg"
    case .other: "Other"
    }
  }
}

/// Maps recipe ingredient names to `IngredientKey`s, and keys to a name and a shelf.
///
/// `StarterIngredientCatalog` is a small hand-written table; CatalogKit's taxonomy will replace
/// it behind this protocol (`Catalog.items(forIngredient:)` → keys).
protocol IngredientCatalog: Sendable {
  /// The keys that satisfy a recipe line. Any one of them is enough: "Bourbon or rye whiskey" →
  /// `[bourbon, rye]`. Never empty.
  func keys(forIngredient name: String) -> [IngredientKey]
  /// Name shown in the picker and in "Missing: …".
  func displayName(of key: IngredientKey) -> String
  func group(of key: IngredientKey) -> IngredientGroup
  /// Always at hand (water): never asked for, never missing.
  func isStaple(_ key: IngredientKey) -> Bool
}

extension IngredientCatalog {
  /// Every key the recipes use (garnishes included), for the picker.
  func keys(in recipes: [Recipe]) -> Set<IngredientKey> {
    var keys = Set<IngredientKey>()
    for recipe in recipes {
      for ingredient in recipe.ingredients {
        keys.formUnion(self.keys(forIngredient: ingredient.name))
      }
    }
    return keys.filter { !isStaple($0) }
  }
}
