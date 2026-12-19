import RecipeKit

/// One set of pours for the ingredient list and every step, including pours in later steps.
/// Round after scaling. The stored recipe, editor and shared payload keep the original measures.
struct RecipeQuantities {
  private let servings: Int
  private let volumeUnit: VolumeUnit
  private var adjusted: [RecipeIngredient: Measure] = [:]

  init(_ recipe: Recipe, servings: Int = 1, volumeUnit: VolumeUnit) {
    self.servings = servings
    self.volumeUnit = volumeUnit
    guard volumeUnit == .oz else { return }

    let pours = recipe.ingredients.compactMap { ingredient -> (RecipeIngredient, Double)? in
      guard !ingredient.isGarnish, !ingredient.isOptional,
        let measure = ingredient.amount?.measure, measure.upTo == nil,
        measure.followsVolumeUnit(for: ingredient.name),
        let ml = measure.scaled(by: Double(servings)).millilitres, ml.isFinite, ml > 0
      else { return nil }
      return (ingredient, ml)
    }
    let plan = Self.roundedPours(pours.map { $0.1 }, servings: servings)
    for (ingredient, ml) in pours {
      if let value = plan?[ml] {
        let unit: MeasureUnit = Self.useTeaspoons(value) ? .teaspoon : .oz
        adjusted[ingredient] = Measure(value, .ml).converted(to: unit)
      } else {
        // No balanced set fits (e.g. three equal 20 ml pours). Keep the original units.
        adjusted[ingredient] = ingredient.amount?.measure?.scaled(by: Double(servings))
      }
    }
  }

  subscript(_ ingredient: RecipeIngredient) -> IngredientQuantity {
    if let measure = adjusted[ingredient] { return IngredientQuantity(measure) }
    return IngredientQuantity(ingredient, servings: servings, volumeUnit: volumeUnit)
  }

  private static func useTeaspoons(_ ml: Double) -> Bool {
    ml == 5 || ml == 10
  }

  /// Keys and values are scaled ml. Equal amounts move together and larger pours stay at
  /// least as large. A teaspoon or two is easier to measure exactly than a sixth of an ounce.
  private static func roundedPours(_ target: [Double], servings: Int) -> [Double: Double]? {
    let counts = Dictionary(target.map { ($0, 1.0) }, uniquingKeysWith: +)
    let distinct = counts.keys.sorted()
    // Bound the search even for arbitrary imports. At most two choices per distinct pour.
    guard !distinct.isEmpty, distinct.count <= 12 else { return nil }
    let quarter = MeasureUnit.millilitresPerOunce / 4
    let choices = distinct.map { ml -> [Double] in
      if useTeaspoons(ml) { return [ml] }
      let lower = (ml / quarter).rounded(.down) * quarter
      if lower == ml { return [ml] }
      return [lower, lower + quarter].filter { abs($0 - ml) <= ml * 0.20 }
    }
    let total = target.reduce(0, +)
    var candidate: [Double: Double] = [:]
    var best: [Double: Double]?
    var bestRank = (1, Double.infinity, Double.infinity)

    func search(_ index: Int, minimum: Double, volume: Double) {
      if index < distinct.count {
        let ml = distinct[index]
        for value in choices[index] where value >= minimum {
          candidate[ml] = value
          search(index + 1, minimum: value, volume: volume + value * counts[ml, default: 0])
        }
        return
      }

      let delta = abs(volume - total)
      guard delta <= min(total * 0.10, 10 * Double(servings)) else { return }
      // Prefer the 5% band. Within a band, minimize the fraction of liquid redistributed
      // between ingredients. Give broken 2:1 pairs and volume drift smaller penalties.
      var shift = 0.0
      var broken = 0.0
      for ml in distinct {
        guard let value = candidate[ml], let count = counts[ml] else { return }
        shift += count * abs(ml / total - value / volume)
        if let twice = candidate[2 * ml], twice != 2 * value { broken += count * ml / total }
      }
      let drift = delta / total
      let score = shift / 2 + 0.1 * broken + 0.3 * drift
      let rank = (drift > 0.05 ? 1 : 0, score, drift)
      if rank < bestRank {
        bestRank = rank
        best = candidate
      }
    }
    search(0, minimum: 0, volume: 0)
    return best
  }
}

extension Measure {
  /// Bar spoons and dry measures stay as written, even in a metric recipe.
  func followsVolumeUnit(for name: String) -> Bool {
    unit == .ml || unit == .oz
      || ((unit == .teaspoon || unit == .tablespoon) && !IngredientQuantity.isDry(name))
  }
}
