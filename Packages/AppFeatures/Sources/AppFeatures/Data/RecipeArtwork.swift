import RecipeKit

extension Artwork {
  /// The art for a recipe: its bundled asset if it has one, otherwise a placeholder in the
  /// recipe's glass with a stable, per-recipe liquid color. Real illustrations land in #8.
  static func recipe(_ recipe: Recipe) -> Artwork {
    if case .asset(let name)? = recipe.image { return .asset(name) }
    var art = PlaceholderArt(seed: recipe.id)
    art.glass = PlaceholderArt.Glass(recipe.glass)
    return .placeholder(art)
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
