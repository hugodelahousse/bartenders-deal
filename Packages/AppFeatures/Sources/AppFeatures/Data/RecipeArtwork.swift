import RecipeKit

extension Artwork {
  /// The art for a recipe in the app's style: its painting framed for the slot, or its plate's
  /// drink alone.
  static func recipe(_ recipe: Recipe) -> Artwork {
    .recipe(RecipeArt(recipe: recipe, slot: .glass))
  }

  /// The top of a recipe's page: the drink as on its card, or the painting, full-bleed. The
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

  /// Starts preparing the art of recipes about to show, in the current style: decoding their
  /// paintings, or drawing their plates.
  @MainActor static func prefetch(_ recipes: some Sequence<Recipe>, slot: PlateSlot = .glass) {
    if let style = Appearance.shared.current.plateStyle {
      RecipePlates.prefetch(recipes, style: style, slot: slot)
    } else {
      IllustrationCache.prefetch(recipes)
    }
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
