import CatalogKit
import Foundation

/// The bar vocabulary shipped in CatalogKit (`ingredients.json`), with the relationship graph's
/// purchase keys.
///
/// Names are normalized (case, diacritics, a leading "fresh") and looked up among the keys'
/// names: "London dry gin" is gin, Cointreau and triple sec are orange liqueur, "Fresh lime
/// juice" is lime juice (made from limes). Names it doesn't know become their own key, so new
/// recipes still match exactly.
struct BundledIngredientCatalog: IngredientCatalog {
  static let shared = BundledIngredientCatalog(graph: .bundled)

  let graph: IngredientGraph
  var vocabulary: CatalogKit.IngredientVocabulary { graph.vocabulary }

  func keys(forIngredient name: String) -> [IngredientKey] {
    vocabulary.keys(forIngredient: name)
  }

  func displayName(of key: IngredientKey) -> String { vocabulary.displayName(of: key) }

  func group(of key: IngredientKey) -> IngredientGroup { vocabulary.shelf(of: key) }

  func isStaple(_ key: IngredientKey) -> Bool { vocabulary.isStaple(key) }

  func purchaseKey(for key: IngredientKey) -> IngredientKey { graph.purchaseKey(for: key) }

  /// Whether `name` is listed (as opposed to falling back to its own key).
  func knows(_ name: String) -> Bool { vocabulary.knows(name) }

  /// Lowercased, diacritics folded, single-spaced, without a leading "fresh".
  static func normalize(_ name: String) -> String {
    CatalogKit.IngredientVocabulary.normalize(name)
  }
}
