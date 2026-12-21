import CatalogKit
import Foundation
import RecipeKit

#if DEBUG || AUTOMATION

/// Deterministic data for routes, tests and previews: the bundled seeds (IBA + common classics)
/// in an in-memory store.
///
///     Fixtures.recipe("iba.negroni")        // one seeded recipe (traps on an unknown ID)
///     Fixtures.library.recipes              // IBA + classics, sorted by name
///     .modelContainer(Fixtures.library.container)  // for views that use @Query
@MainActor
public enum Fixtures {
  /// Shared so every route and test reads the same store without re-importing.
  public static let library = RecipeLibrary.inMemory()
  static let catalog = try? Catalog.bundled()

  /// Favorites in memory: by default a few drinks, some the home bar makes, some it doesn't.
  public static func makeBook(
    _ ids: [RecipeID] = [
      "iba.negroni", "iba.mojito", "iba.mai-tai", "iba.zombie", "iba.fernandito",
    ]
  ) -> RecipeBook {
    let book = makeEmptyBook()
    let date = Date(timeIntervalSince1970: 1_700_000_000)
    for id in ids { book.add(id, at: date) }
    return book
  }

  static func makeEmptyBook() -> RecipeBook {
    RecipeBook(knownRecipeIDs: Set(library.recipes.map(\.id)))
  }

  /// The seed plus a few user recipes and notes, for the My Recipes screens:
  /// - `user.sample`: "Mezcal Negroni", a remix of the Negroni, with two notes
  /// - `user.garden-collins`: an original recipe
  /// - two notes on `iba.negroni`
  /// Separate from `library` so the seed-only routes don't change.
  public static let myLibrary: RecipeLibrary = {
    let library = RecipeLibrary.inMemory()
    do {
      try seedMyRecipes(into: library)
    } catch {
      fatalError("Fixture user recipes failed to save: \(error)")
    }
    return library
  }()

  /// Noon UTC on Dec 1, 2026, then one day per step: dates that print the same in any time zone.
  static func day(_ offset: Int) -> Date {
    Date(timeIntervalSince1970: 1_796_126_400 + Double(offset) * 86_400)
  }

  private static func seedMyRecipes(into library: RecipeLibrary) throws {
    var mezcal = library.recipe(id: "iba.negroni")!.remix(id: "user.sample", name: "Mezcal Negroni")
    mezcal.summary = "The Negroni with smoke: mezcal for gin, and a grapefruit twist."
    mezcal.ingredients[0] = RecipeIngredient(name: "Mezcal", amount: .ml(30))
    if let garnish = mezcal.ingredients.firstIndex(where: \.isGarnish) {
      mezcal.ingredients[garnish] = RecipeIngredient(name: "Grapefruit peel", isGarnish: true)
    }
    mezcal.tags.baseSpirits = [.mezcal, .bitterOrLiqueur]
    mezcal.tags.flavors.append(.smoky)
    try library.save(mezcal, now: day(1))

    var collins = Recipe.newUserRecipe(id: "user.garden-collins")
    collins.name = "Garden Collins"
    collins.summary = "A long, green gin sour with cucumber and basil."
    collins.technique = .shake
    collins.glass = .highball
    collins.ice = .cubes
    collins.ingredients = [
      RecipeIngredient(name: "Gin", amount: .ml(50)),
      RecipeIngredient(name: "Fresh lemon juice", amount: .ml(25)),
      RecipeIngredient(name: "Sugar syrup", amount: .ml(15)),
      RecipeIngredient(name: "Basil", amount: .measured(Measure(4, .leaf))),
      RecipeIngredient(name: "Soda water", amount: .approximate(.topUp)),
      RecipeIngredient(name: "Cucumber slice", isGarnish: true),
    ]
    collins.steps = [
      "Shake gin, lemon, syrup and basil hard with ice.",
      "Strain into a highball over fresh ice and top with soda.",
    ]
    collins.tags = RecipeTags(
      baseSpirits: [.gin], flavors: [.herbal, .refreshing], strength: .light)
    try library.save(collins, now: day(2))

    try library.addNote("Use Cocchi di Torino instead of Carpano.", to: "iba.negroni", now: day(3))
    try library.addNote(
      "Stir 30 seconds longer when the vermouth is straight from the fridge.", to: "iba.negroni",
      now: day(5))
    try library.addNote(
      "Del Maguey Vida works; Montelobos was too smoky.", to: "user.sample", now: day(2))
    try library.addNote("Half an orange slice in the glass too.", to: "user.sample", now: day(4))
  }

  /// A seeded recipe by ID, e.g. `iba.negroni` or `common.gin-and-tonic`. IDs are listed in
  /// RecipeKit's `iba-cocktails.json` and `common-cocktails.json`.
  public static func recipe(_ id: RecipeID) -> Recipe {
    guard let recipe = library.recipe(id: id) else {
      fatalError("No seeded recipe \(id)")
    }
    return recipe
  }

  static var groupedRecipes: [Recipe] {
    ["iba.americano", "iba.daiquiri", "iba.negroni", "iba.zombie"].map(recipe)
  }

  static let groupingDemoBar: Set<IngredientKey> = ["gin", "campari", "sweet-vermouth", "sugar"]

  /// `recipes/home`: a home enthusiast's bar, about 15 bottles plus fresh things (journey 1). No rye
  /// (bourbon stands in), no soda water (one away from the Americano and Collinses).
  static let homeBar: Set<IngredientKey> = [
    "gin", "vodka", "white-rum", "bourbon", "tequila", "campari", "aperol", "sweet-vermouth",
    "dry-vermouth", "orange-liqueur", "coffee-liqueur", "angostura", "sparkling-wine",
    "tonic-water", "ginger-beer", "lime", "lemon", "orange", "mint", "sugar", "eggs",
  ]

  /// `recipes/substitutes`: classics a bar covers exactly, with stand-ins, or not at all.
  static var substitutesRecipes: [Recipe] {
    [
      "iba.negroni", "iba.boulevardier", "iba.manhattan", "iba.daiquiri", "iba.margarita",
      "iba.whiskey-sour", "iba.moscow-mule", "iba.old-fashioned", "iba.americano",
    ].map(recipe)
  }

  /// No rye, no Campari, no limes: bourbon, Aperol and lemons stand in. Sugar makes the syrup.
  /// A shopping list for the home bar: bottles that each unlock something, newest last.
  static let shoppingItems: [IngredientKey] = [
    "soda-water", "aperol", "rye", "ginger-beer", "lager",
  ]

  static let substitutesDemoBar: Set<IngredientKey> = [
    "bourbon", "aperol", "sweet-vermouth", "gin", "lemon", "sugar", "white-rum", "tequila",
    "orange-liqueur", "vodka", "ginger-ale", "angostura",
  ]

  /// `catalog/item/cat.lime/unlocks`: a rum-and-sugar bar that's out of limes.
  static let limelessBar: Set<IngredientKey> = [
    "white-rum", "sugar", "mint", "soda-water", "tequila", "orange-liqueur", "vodka",
    "ginger-beer", "gin", "cachaca",
  ]

  /// The seed repeated until there are `count` rows, with unique IDs and names
  /// ("Negroni No. 2"…). For scroll perf: ~150 rows scroll by too fast to catch hitches.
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

// MARK: Sharing

extension Fixtures {
  /// A recipe as it arrives from a friend's phone: their remix of the Negroni, not in any fixture
  /// library. `revision` lets a route show an update of a copy imported earlier.
  static func friendsRecipe(revision: Int = 2) -> Recipe {
    var recipe = recipe("iba.negroni").remix(id: "user.friend-rosemary", name: "Rosemary Negroni")
    recipe.summary = "Mezcal and Campari, with a rosemary sprig slapped over the glass."
    recipe.ingredients[0] = RecipeIngredient(name: "Mezcal", amount: .ml(30))
    if let garnish = recipe.ingredients.firstIndex(where: \.isGarnish) {
      recipe.ingredients[garnish] = RecipeIngredient(name: "Rosemary sprig", isGarnish: true)
    }
    recipe.tags.baseSpirits = [.mezcal, .bitterOrLiqueur]
    recipe.revision = revision
    return recipe
  }

  /// The friend's display name on shares.
  static let friendsName = "Sam"

  /// A friend's recipe share.
  static func friendsRecipePayload(revision: Int = 2) -> SharePayload {
    .recipe(friendsRecipe(revision: revision), sharedBy: friendsName, sharedAt: day(6))
  }

  /// A friend's book ("Sam's Favorites"): their remix plus four classics.
  static var friendsBookPayload: SharePayload {
    let classics = ["iba.negroni", "iba.mojito", "iba.mai-tai", "iba.zombie"].map(recipe)
    return .book(
      title: ShareText.bookTitle(by: friendsName), recipes: [friendsRecipe()] + classics,
      sharedBy: friendsName, sharedAt: day(6))
  }

  /// A fresh seeded library (never the shared ones) for screens that write to it.
  static func scratchLibrary() -> RecipeLibrary { RecipeLibrary.inMemory() }

  /// A scratch library that imported `friendsRecipe(revision: 1)` earlier.
  static func libraryWithOlderImport() -> RecipeLibrary {
    let library = scratchLibrary()
    let older = SharePayload.recipe(
      friendsRecipe(revision: 1), sharedBy: friendsName, sharedAt: day(1))
    do {
      let plan = try ShareImporter.plan(older, in: library.container.mainContext)
      try ShareImporter.apply(plan, in: library.container.mainContext, now: day(1))
    } catch {
      fatalError("Fixture import failed: \(error)")
    }
    library.reload()
    return library
  }

  /// `libraryWithOlderImport()`, shared by the routes that only read it.
  static let importedLibrary = libraryWithOlderImport()

  /// The friend's recipe as imported into `importedLibrary` ("From Sam" on detail, route `import/recipe/opened`).
  static var importedRecipe: Recipe {
    guard let recipe = importedLibrary.userRecipes.first else { fatalError("No imported recipe") }
    return recipe
  }
}

#endif
