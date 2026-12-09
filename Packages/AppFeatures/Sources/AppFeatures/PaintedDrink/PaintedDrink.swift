import Foundation
import RecipeKit

/// Everything the painted 2.5D kit needs to draw a drink, derived from recipe data only: #31's
/// procedural params (glass, ice, color, foam, garnish) plus a few extras the painting needs
/// (glass variant, fill level, a floated or sunk second tone). Unknown values fall back to
/// something plausible, so new recipes paint without any per-drink work.
///
/// It's also the kit's parametric entry point: build one by hand (a user's own recipe, a preview)
/// with any glass, color, ice, garnish and fill.
public struct PaintedDrink: Hashable, Sendable {
  public enum Tone: Hashable, Sendable {
    /// Floated on top (Dark 'n' Stormy rum, New York Sour wine).
    case top(RGBA)
    /// Sunk to the bottom and fading up (Tequila Sunrise grenadine, Bramble mûre).
    case bottom(RGBA)
  }

  /// Liquid color, ice, foam, bubbles, rim, garnishes and seed (#31's params).
  public var base: ProceduralDrink
  public var vessel: PaintedGlass
  /// How full the glass is, 0 (low end of the vessel's fill range) … 1 (high end).
  public var fullness: Double
  public var secondTone: Tone?

  public init(
    base: ProceduralDrink, vessel: PaintedGlass, fullness: Double = 0.6, secondTone: Tone? = nil
  ) {
    self.base = base
    self.vessel = vessel
    self.fullness = fullness
    self.secondTone = secondTone
  }

  public init(recipe: Recipe) {
    base = ProceduralDrink(recipe: recipe)
    vessel = Vessel.Kind(recipe.glass, recipeID: recipe.id)

    let volume = recipe.mixIngredients.reduce(0) { $0 + ProceduralDrink.millilitres($1.amount) }
    let capacity = Vessel.of(vessel).capacity
    let displaced = recipe.ice == .none ? 1.1 : 1.6
    fullness = min(1, max(0, volume * displaced / capacity - 0.35) / 0.65)

    // "float the {0:rum} on top" / "pour in the {2:grenadine} so it sinks".
    let steps = recipe.steps.map { $0.lowercased() }
    func ingredient(after keyword: String, in step: String) -> RecipeIngredient? {
      guard let range = step.range(of: keyword) else { return nil }
      let rest = step[range.upperBound...]
      guard let open = rest.firstIndex(of: "{"),
        let colon = rest[open...].firstIndex(of: ":"),
        let index = Int(rest[rest.index(after: open)..<colon]),
        recipe.ingredients.indices.contains(index)
      else { return nil }
      return recipe.ingredients[index]
    }
    var tone: Tone?
    for step in steps {
      if let i = ingredient(after: "float the", in: step) {
        tone = .top(ProceduralDrink.blend([i]).opacity(0.95))
      } else if step.contains("sink") || step.contains("bleeds down"),
        let i = ingredient(after: "the", in: step)
      {
        tone = .bottom(ProceduralDrink.blend([i]).opacity(0.95))
      }
    }
    secondTone = tone
  }

  /// Stable across launches (unlike `hashValue`): the cache key for painted bitmaps.
  var stableKey: String { String(describing: self) }
}
