import Foundation
import RecipeKit

/// Deterministic data for routes, tests and previews: the bundled IBA seed in an in-memory store.
///
///     Fixtures.recipe("iba.negroni")        // one seeded recipe (traps on an unknown ID)
///     Fixtures.library.recipes              // all 102, sorted by name
///     .modelContainer(Fixtures.library.container)  // for views that use @Query
@MainActor
public enum Fixtures {
  /// Shared so every route and test reads the same store without re-importing.
  public static let library = RecipeLibrary.inMemory()

  public static func makeBook() -> RecipeBook {
    let book = RecipeBook(knownRecipeIDs: Set(library.recipes.map(\.id)))
    let date = Date(timeIntervalSince1970: 1_700_000_000)
    for id in ["iba.negroni", "iba.mojito", "iba.mai-tai", "iba.zombie", "iba.fernandito"] {
      book.add(id, at: date)
    }
    return book
  }

  static var zombieMethodSnapshotRecipe: Recipe {
    var zombie = recipe("iba.zombie")
    // Keep the original method snapshot's prose while exercising tag stripping on the garnish.
    zombie.steps[0] = "Put everything in a blender with about 170 g of cracked ice."
    return zombie
  }

  /// A seeded recipe by ID, e.g. `iba.negroni`. IDs are listed in RecipeKit's `iba-cocktails.json`.
  public static func recipe(_ id: RecipeID) -> Recipe {
    guard let recipe = library.recipe(id: id) else {
      fatalError("No seeded recipe \(id)")
    }
    return recipe
  }

  /// The seed repeated until there are `count` rows, with unique IDs and names
  /// ("Negroni No. 2"…). For scroll perf: 102 rows scroll by too fast to catch hitches.
  public static func stressRecipes(count: Int = 1_000) -> [Recipe] {
    let seed = library.recipes
    guard !seed.isEmpty else { return [] }
    return (0..<count).map { index in
      var recipe = seed[index % seed.count]
      let round = index / seed.count
      if round > 0 {
        recipe.id += "#\(round + 1)"
        recipe.name += " No. \(round + 1)"
      }
      return recipe
    }
  }
}
