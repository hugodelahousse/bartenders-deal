import CatalogKit
import RecipeKit

/// One set of pours for the ingredient list and every step, including pours in later steps.
/// Round after scaling. The stored recipe and shared payload keep the original measures; a remix
/// starts from these (`RecipeDraft.remix`).
struct RecipeQuantities {
  private let servings: Int
  private let volumeUnit: VolumeUnit
  private var adjusted: [RecipeIngredient: IngredientQuantity] = [:]
  /// The highball mixer that reads "Top up", with its guide in ounces.
  private(set) var mixer: (ingredient: RecipeIngredient, guide: Measure)?

  init(_ recipe: Recipe, servings: Int = 1, volumeUnit: VolumeUnit) {
    self.servings = servings
    self.volumeUnit = volumeUnit
    guard volumeUnit == .oz else { return }

    let pours = recipe.ingredients.compactMap(Pour.init)
    let factor = Double(servings)
    let highball = Self.highball(in: recipe, pours: pours)
    let fixed = pours.filter { $0.ingredient != highball?.mixer.ingredient }
    let target = fixed.map { $0.ml * factor }
    let scale = Self.spiritScale(pours)
    let plan =
      Self.roundedPours(target, servings: servings, scale: scale)
      ?? (scale == 1 ? nil : Self.roundedPours(target, servings: servings, scale: 1))
    for (pour, ml) in zip(fixed, target) {
      let ingredient = pour.ingredient
      guard let value = plan?[ml] else {
        // No balanced set fits (e.g. three equal 20 ml pours). Keep the original units.
        adjusted[ingredient] = IngredientQuantity(pour.measure.scaled(by: factor))
        continue
      }
      let unit: MeasureUnit = Self.useTeaspoons(value) ? .teaspoon : .oz
      if let measure = Measure(value, .ml).converted(to: unit) {
        adjusted[ingredient] = IngredientQuantity(measure)
      }
    }

    // The mixer follows the actual pour. It shouldn't decide how much spirit goes in the glass.
    if let (base, mixer) = highball {
      let original = base.ml * factor
      let scale = (plan?[original] ?? original) / original
      let ml = mixer.ml * factor
      let half = MeasureUnit.millilitresPerOunce / 2
      let ideal = ml * scale
      let lower = (ideal / half).rounded(.down) * half
      let estimate =
        [lower, lower + half]
        .filter { abs($0 - ml) <= ml * Self.maxChange }
        .min { abs($0 - ideal) < abs($1 - ideal) } ?? ml
      let guide = Measure(estimate / MeasureUnit.millilitresPerOunce, .oz)
      self.mixer = (mixer.ingredient, guide)
      adjusted[mixer.ingredient] = IngredientQuantity(
        quantity: IngredientQuantity.topUp, unit: nil, topUpGuide: IngredientQuantity(guide).text)
    }
  }

  private static let maxChange = 0.20

  subscript(_ ingredient: RecipeIngredient) -> IngredientQuantity {
    adjusted[ingredient]
      ?? IngredientQuantity(ingredient, servings: servings, volumeUnit: volumeUnit)
  }

  /// Classify individual pours, not recipe tags: gin and triple sec play different roles.
  private struct Pour {
    let ingredient: RecipeIngredient
    let measure: Measure
    let ml: Double
    let shelf: IngredientShelf
    let keys: [IngredientKey]

    init?(_ ingredient: RecipeIngredient) {
      guard !ingredient.isGarnish, !ingredient.isOptional,
        let measure = ingredient.amount?.measure, measure.upTo == nil,
        measure.followsVolumeUnit(for: ingredient.name),
        let ml = measure.millilitres, ml.isFinite, ml > 0
      else { return nil }
      self.ingredient = ingredient
      self.measure = measure
      self.ml = ml
      let catalog = BundledIngredientCatalog.shared
      keys = catalog.keys(forIngredient: ingredient.name)
      let shelves = Set(keys.map(catalog.group))
      shelf = shelves.count == 1 ? shelves.first ?? .other : .other
    }

    var alcoholic: Bool {
      shelf == .spirits || shelf == .liqueurs || shelf == .vermouthAndWine
    }
  }

  /// Pick a familiar base per drink before scaling the batch. Leave equal partners, explicit
  /// ounce recipes and unusually small/large bases alone. A 15 ml float is a modifier.
  private static func spiritScale(_ pours: [Pour]) -> Double {
    let bottles = pours.filter(\.alcoholic).sorted { $0.ml > $1.ml }
    guard let base = bottles.first, base.shelf == .spirits,
      !pours.contains(where: { $0.measure.unit == .oz }),
      bottles.dropFirst().first?.ml != base.ml
    else { return 1 }
    let second = bottles.dropFirst().first?.ml ?? 0
    let ounce = MeasureUnit.millilitresPerOunce
    for ounces in (second >= 20 ? [1.5, 2.0] : [2.0, 1.5]) {
      let preferred = ounces * ounce
      if abs(preferred - base.ml) <= base.ml * maxChange { return preferred / base.ml }
    }
    return 1
  }

  /// A long mixer in a built drink can fill the space left by the ice. Keep split juices,
  /// equal parts and mixers poured before a float measured. A mixer written in ounces is meant as
  /// written; one in ml stays flexible beside an ounce base, which is how remixes store it.
  private static func highball(in recipe: Recipe, pours: [Pour]) -> (base: Pour, mixer: Pour)? {
    guard recipe.technique == .build, recipe.glass == .highball || recipe.glass == .copperMug,
      let base = pours.first(where: { $0.alcoholic }),
      base.measure.unit == .ml || base.measure.unit == .oz,
      pours.filter(\.alcoholic).count == 1
    else { return nil }
    let mixers = pours.filter { pour in
      // Rounding can bring a short mixer level with its base (50 and 60 ml, remixed at 2 oz).
      let longer = base.measure.unit == .oz ? pour.ml >= base.ml : pour.ml > base.ml
      guard pour.ml >= 60, longer, pour.measure.unit == .ml else { return false }
      if pour.shelf == .mixers { return !pour.keys.contains("water") }
      return pours.count == 2 && pour.shelf == .juiceAndFresh
        && pour.keys.allSatisfy {
          $0.rawValue.hasSuffix("-juice")
        }
    }
    guard mixers.count == 1, let mixer = mixers.first else { return nil }
    for step in recipe.steps {
      let named = recipe.stepSegments(step).compactMap { part -> RecipeIngredient? in
        if case .ingredient(let i, _) = part { return recipe.ingredients[i] }
        return nil
      }
      if named.contains(base.ingredient) { break }
      if named.contains(mixer.ingredient) { return nil }
    }
    return (base, mixer)
  }

  static func useTeaspoons(_ ml: Double) -> Bool {
    ml == 5 || ml == 10
  }

  /// Keys and values are scaled ml. Equal amounts move together and larger pours stay at
  /// least as large. A teaspoon or two is easier to measure exactly than a sixth of an ounce.
  private static func roundedPours(_ target: [Double], servings: Int, scale: Double) -> [Double:
    Double]?
  {
    let counts = Dictionary(target.map { ($0, 1.0) }, uniquingKeysWith: +)
    let distinct = counts.keys.sorted()
    // Bound the search even for arbitrary imports. At most two choices per distinct pour.
    guard !distinct.isEmpty, distinct.count <= 12 else { return nil }
    let quarter = MeasureUnit.millilitresPerOunce / 4
    let choices = distinct.map { ml -> [Double] in
      if useTeaspoons(ml) { return [ml] }
      let ideal = ml * scale
      let lower = (ideal / quarter).rounded(.down) * quarter
      if lower == ideal { return [lower] }
      return [lower, lower + quarter].filter { abs($0 - ml) <= ml * maxChange }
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

      // An anchored recipe may grow by up to 20% (50 ml to 2 oz). Compare rounding
      // error to the proportionally scaled drink, not to the old glass size.
      let ideal = total * scale
      let delta = abs(volume - ideal)
      guard delta <= min(ideal * 0.10, 10 * Double(servings)) else { return }
      // Prefer the 5% band. Within a band, minimize the fraction of liquid redistributed
      // between ingredients. Give broken 2:1 pairs and volume drift smaller penalties.
      var shift = 0.0
      var broken = 0.0
      for ml in distinct {
        guard let value = candidate[ml], let count = counts[ml] else { return }
        shift += count * abs(ml / total - value / volume)
        if let twice = candidate[2 * ml], twice != 2 * value { broken += count * ml / total }
      }
      let drift = delta / ideal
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

extension RecipeIngredient {
  /// Whether its amount reads differently in ml and oz. Dashes, leaves and "top up" don't.
  var followsVolumeUnit: Bool {
    guard case .measured(let measure)? = amount else { return false }
    return measure.followsVolumeUnit(for: name)
  }
}
