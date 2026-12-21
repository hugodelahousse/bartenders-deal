import Foundation

/// A renderer capability. The optional, local interpretation is never part of a
/// stored or shared recipe.
public enum PreparationCue: String, Codable, CaseIterable, Sendable {
  case loadShaker, loadGlass, mixingGlass, addIce, topUpIce
  case shake, stir, muddle, blend, transferToShaker, serve
  case warm, empty, saltRim, sugarRim, halfRim
  case spoonFoam, foamDots, garnish, straw, sidePour
}

public struct PreparationHint: Codable, Sendable, Equatable {
  public let actions: Set<PreparationCue>
  public let ingredients: [Int]

  public init(actions: Set<PreparationCue>, ingredients: [Int]) {
    self.actions = actions
    self.ingredients = ingredients
  }
}
