import Foundation

@testable import CatalogKit

/// RecipeKit's bundled seeds, read straight from its resources (CatalogKit doesn't depend on
/// RecipeKit, and RecipeKit needs SwiftData).
enum SeedData {
  struct Recipe: Decodable {
    var id: String
    var ingredients: [Ingredient]

    var lines: [IngredientLine] {
      ingredients.map {
        IngredientLine($0.name, isOptional: $0.optional ?? false, isGarnish: $0.garnish ?? false)
      }
    }
  }

  struct Ingredient: Decodable {
    var name: String
    var optional: Bool?
    var garnish: Bool?
  }

  private struct File: Decodable { var recipes: [Recipe] }

  static let seeds = ["iba-cocktails", "common-cocktails"]

  static func recipes(_ seed: String) throws -> [Recipe] {
    let url = URL(filePath: #filePath)
      .deletingLastPathComponent()
      .appending(path: "../../../RecipeKit/Sources/RecipeKit/Resources/\(seed).json")
      .standardized
    return try JSONDecoder().decode(File.self, from: Data(contentsOf: url)).recipes
  }

  /// Both seeds: the full bundled library.
  static func library() throws -> [Recipe] {
    try seeds.flatMap(recipes)
  }

  static func prepared(_ graph: IngredientGraph = .bundled) throws -> [PreparedRecipe] {
    try library().map { graph.prepare(id: $0.id, lines: $0.lines) }
  }
}
