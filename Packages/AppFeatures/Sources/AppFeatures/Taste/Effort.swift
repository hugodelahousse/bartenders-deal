import RecipeKit

/// Minutes from bottles out to glass in hand, judged from technique and how many things go in.
/// Rough, and only ever shown as "3 min" next to the technique.
enum Effort {
  static func minutes(_ recipe: Recipe) -> Int {
    let base =
      switch recipe.technique {
      case .build: 1
      case .stir, .shake, .muddle, .swizzle: 3
      case .blend: 5
      }
    let mixed = recipe.ingredients.filter { !$0.isGarnish }.count
    return base + max(0, mixed - 3)
  }
}
