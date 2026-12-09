import RecipeKit

extension Artwork {
  /// The art for a recipe: its bundled asset if it has one, otherwise the drink drawn
  /// procedurally from the recipe (glass, ice, color, garnish). Real illustrations land in #8.
  static func recipe(_ recipe: Recipe) -> Artwork {
    if case .asset(let name)? = recipe.image { return .asset(name) }
    return .placeholder(PlaceholderArt(recipe: recipe))
  }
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
