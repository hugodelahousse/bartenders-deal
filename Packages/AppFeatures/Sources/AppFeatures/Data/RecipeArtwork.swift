import RecipeKit

extension Artwork {
  /// The art for a recipe: its bundled illustration (by recipe ID), framed for the slot it fills,
  /// or a placeholder in the recipe's glass with a stable per-recipe liquid color when there is
  /// no art yet. See `Artwork.cocktail(_:)`.
  static func recipe(_ recipe: Recipe) -> Artwork { .cocktail(recipe) }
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
