import Foundation
import RecipeKit

/// Plain-text renderings of RecipeKit values for the placeholder screens.
enum RecipeFormatting {
  /// "Gin · Build", from the base spirits and technique.
  static func subtitle(_ recipe: Recipe) -> String {
    (recipe.tags.baseSpirits.prefix(2).map(name) + [name(recipe.technique)])
      .joined(separator: " · ")
  }

  /// "30 ml Gin", "A few drops Saline", "Soda water, to top up", "Orange slice (half)".
  static func line(_ ingredient: RecipeIngredient) -> String {
    var text: String
    switch ingredient.amount {
    case nil:
      text = ingredient.name
    case .measured(let measure)?:
      text = "\(amount(measure)) \(ingredient.name)"
    case .approximate(let approx, let unit)?:
      switch approx {
      case .few:
        text = "A few \(unit.map { unitName($0, plural: true) + " " } ?? "")\(ingredient.name)"
      case .splash: text = "A splash of \(ingredient.name)"
      case .topUp: text = "\(ingredient.name), to top up"
      case .toTaste: text = "\(ingredient.name), to taste"
      }
    }
    if let note = ingredient.note { text += " (\(note))" }
    if ingredient.isOptional { text += " (optional)" }
    return text
  }

  /// "30 ml", "6–8 leaves", "1 bar spoon".
  static func amount(_ measure: Measure) -> String {
    let value =
      measure.upTo.map { "\(number(measure.value))–\(number($0))" } ?? number(measure.value)
    let plural = (measure.upTo ?? measure.value) != 1
    return "\(value) \(unitName(measure.unit, plural: plural))"
  }

  static func number(_ value: Double) -> String {
    value.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US")))
  }

  static func unitName(_ unit: MeasureUnit, plural: Bool) -> String {
    switch unit {
    case .ml, .oz: unit.rawValue
    case .barSpoon: plural ? "bar spoons" : "bar spoon"
    case .teaspoon: plural ? "teaspoons" : "teaspoon"
    case .tablespoon: plural ? "tablespoons" : "tablespoon"
    case .dash: plural ? "dashes" : "dash"
    case .drop: plural ? "drops" : "drop"
    case .piece: plural ? "pieces" : "piece"
    case .cube: plural ? "cubes" : "cube"
    case .leaf: plural ? "leaves" : "leaf"
    case .sprig: plural ? "sprigs" : "sprig"
    case .slice: plural ? "slices" : "slice"
    case .wedge: plural ? "wedges" : "wedge"
    case .pinch: plural ? "pinches" : "pinch"
    }
  }

  static func name(_ spirit: BaseSpirit) -> String {
    switch spirit {
    case .rhumAgricole: "Rhum agricole"
    case .cachaca: "Cachaça"
    case .bitterOrLiqueur: "Bitter/liqueur"
    default: spirit.rawValue.capitalized
    }
  }

  /// "IBA", "Classic", "Mine": where a recipe comes from, for the Source filter and detail footer.
  static func name(_ source: RecipeSource) -> String {
    switch source {
    case .iba: "IBA"
    case .classic: "Classic"
    case .user: "Mine"
    }
  }

  static func name(_ technique: Technique) -> String { technique.rawValue.capitalized }

  /// "Shaken", "Stirred": the technique as a card eyebrow.
  static func participle(_ technique: Technique) -> String {
    switch technique {
    case .shake: "Shaken"
    case .stir: "Stirred"
    case .build: "Built"
    case .blend: "Blended"
    case .swizzle: "Swizzled"
    case .muddle: "Muddled"
    }
  }

  static func name(_ glass: Glass) -> String {
    switch glass {
    case .cocktail: "Cocktail glass"
    case .rocks: "Rocks glass"
    case .doubleRocks: "Double rocks"
    case .julepCup: "Julep cup"
    case .copperMug: "Copper mug"
    case .irishCoffee: "Irish coffee glass"
    case .clayCup: "Clay cup"
    default: glass.rawValue.capitalized
    }
  }

  static func name(_ flavor: FlavorProfile) -> String {
    switch flavor {
    case .spiritForward: "Spirit-forward"
    default: flavor.rawValue.capitalized
    }
  }
}
