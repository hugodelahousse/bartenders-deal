import CatalogKit
import Foundation
import RecipeKit

// Bar keys are CatalogKit's `IngredientKey`; the picker's shelves are its `IngredientShelf`.
typealias IngredientGroup = IngredientShelf

/// Maps recipe ingredient names to `IngredientKey`s, and keys to a name and a shelf.
///
/// `BundledIngredientCatalog` reads CatalogKit's `ingredients.json`; tests can swap in their own.
protocol IngredientCatalog: Sendable {
  /// The keys that satisfy a recipe line. Any one of them is enough: "Bourbon or rye whiskey" →
  /// `[bourbon, rye]`. Never empty.
  func keys(forIngredient name: String) -> [IngredientKey]
  /// Name shown in the picker and in "Missing: …".
  func displayName(of key: IngredientKey) -> String
  func group(of key: IngredientKey) -> IngredientGroup
  /// Always at hand (water): never asked for, never missing.
  func isStaple(_ key: IngredientKey) -> Bool
  /// What to put in a bar for `key`: itself, or what it's made from when you don't buy it
  /// (`lemon-juice` → `lemon`, generic `rum` → `white-rum`).
  func purchaseKey(for key: IngredientKey) -> IngredientKey
}

extension IngredientCatalog {
  /// Every key a bar can hold to cover the recipes (garnishes included), for the picker: keys
  /// you don't buy are replaced by what they're made from, staples are left out.
  func keys(in recipes: [Recipe]) -> Set<IngredientKey> {
    var names = Set<String>()
    var keys = Set<IngredientKey>()
    for recipe in recipes {
      for ingredient in recipe.ingredients where names.insert(ingredient.name).inserted {
        for key in self.keys(forIngredient: ingredient.name) { keys.insert(purchaseKey(for: key)) }
      }
    }
    return keys.filter { !isStaple($0) }
  }
}
