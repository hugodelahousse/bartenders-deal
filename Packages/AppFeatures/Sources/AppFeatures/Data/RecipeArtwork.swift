import RecipeKit

extension Artwork {
  /// The art for a recipe in the app's style: its plate's drink alone.
  static func recipe(_ recipe: Recipe) -> Artwork {
    .recipe(RecipeArt(recipe: recipe, slot: .glass))
  }

  /// The top of a recipe's page: the drink as on its card. The
  /// Library card zooms into it, so it shows the same picture.
  static func recipeHero(_ recipe: Recipe) -> Artwork {
    .recipe(RecipeArt(recipe: recipe, slot: .hero))
  }

  /// The drink alone, whole and centred, for art with no text over it: rows, icons, the finish
  /// screen.
  static func recipeCentered(_ recipe: Recipe) -> Artwork {
    .recipe(RecipeArt(recipe: recipe, slot: .centered))
  }

  /// A recipe's whole plate card: drink, title, number and footer.
  static func recipeCard(_ recipe: Recipe) -> Artwork {
    .recipe(RecipeArt(recipe: recipe, slot: .card))
  }

  /// Starts drawing the plates of recipes about to show, in the current style.
  @MainActor static func prefetch(_ recipes: some Sequence<Recipe>, slot: PlateSlot = .glass) {
    RecipePlates.prefetch(recipes, style: Appearance.shared.current.plate, slot: slot)
  }

  /// How many upcoming cards' art to prefetch.
  static let lookahead = 12
}

extension PlaceholderArt.Glass {
  init(_ glass: Glass) {
    switch glass {
    case .rocks, .doubleRocks: self = .rocks
    case .cocktail, .flute, .wine, .goblet, .copo, .hurricane: self = .coupe
    case .highball, .tiki, .julepCup: self = .highball
    case .copperMug, .irishCoffee, .clayCup: self = .mug
    }
  }
}
