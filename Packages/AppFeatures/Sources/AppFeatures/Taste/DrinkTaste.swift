import CatalogKit
import Foundation
import RecipeKit

/// A recipe's taste on CatalogKit's six axes (journey 6): its measured ingredients, resolved to
/// catalog keys the way the bar matcher does, blended by volume and watered down by technique.
/// Garnishes are left out; amounts without a volume ("1 lime", "a splash") count as roughly what
/// they pour.
enum DrinkTaste {
  static func taste(
    of recipe: Recipe, graph: IngredientGraph = .bundled, table: TasteTable = .bundled
  ) -> Taste? {
    let pours = recipe.ingredients.compactMap { ingredient -> TasteTable.Pour? in
      guard !ingredient.isGarnish, let ml = millilitres(ingredient.amount) else { return nil }
      return .init(graph.requirement(for: ingredient.name).keys, millilitres: ml)
    }
    return table.taste(of: pours, technique: recipe.technique.rawValue)
  }

  /// Every recipe's taste by ID; recipes with nothing measurable are left out.
  static func tastes(
    of recipes: [Recipe], graph: IngredientGraph = .bundled, table: TasteTable = .bundled
  ) -> [RecipeID: Taste] {
    var tastes: [RecipeID: Taste] = [:]
    for recipe in recipes {
      tastes[recipe.id] = taste(of: recipe, graph: graph, table: table)
    }
    return tastes
  }

  /// About how much an amount pours. Rough on purpose: a lime gives about 25 ml of juice, a dash
  /// under a millilitre, a top-up a highball's worth.
  static func millilitres(_ amount: Amount?) -> Double? {
    switch amount {
    case .measured(let measure)?:
      if let ml = measure.millilitres { return ml }
      return measure.value * perCount(measure.unit)
    case .approximate(let approximation, let unit)?:
      let count: Double =
        switch approximation {
        case .few: 3
        case .splash: 10
        case .topUp: 60
        case .toTaste: 1
        }
      return approximation == .few ? count * perCount(unit ?? .dash) : count
    case nil:
      return nil
    }
  }

  private static func perCount(_ unit: MeasureUnit) -> Double {
    switch unit {
    case .dash: 0.8
    case .drop: 0.05
    case .pinch: 0.3
    case .piece: 25
    case .cube: 4
    case .leaf: 0.3
    case .sprig: 1
    case .slice: 5
    case .wedge: 7
    case .ml, .oz, .barSpoon, .teaspoon, .tablespoon: 0  // volumes: handled above
    }
  }
}

/// Everything Explore learns a palate from, gathered into `TasteProfile` signals by recipe ID.
enum TasteSignals {
  @MainActor
  static func gather(
    made: MadeDrinks?, saved: [RecipeID], loved: Set<RecipeID>, canMake: [RecipeID]
  ) -> [String: [TasteProfile.Signal]] {
    var signals: [String: [TasteProfile.Signal]] = [:]
    for id in canMake { signals[id, default: []].append(.canMake) }
    for id in saved { signals[id, default: []].append(.saved) }
    for id in loved { signals[id, default: []].append(.loved) }
    for (id, entry) in made?.entries ?? [:] {
      if entry.timesMade > 0 { signals[id, default: []].append(.made(count: entry.timesMade)) }
      switch entry.feedback {
      case .again?: signals[id, default: []].append(.again)
      case .fine?: signals[id, default: []].append(.fine)
      case .notForMe?: signals[id, default: []].append(.notForMe)
      case nil: break
      }
    }
    return signals
  }
}
