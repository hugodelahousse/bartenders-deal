import Foundation
import RecipeKit

/// The volume unit the user reads recipes in. Persisted with `@AppStorage(VolumeUnit.storageKey)`.
public enum VolumeUnit: String, CaseIterable, Sendable {
  case ml
  case oz

  public static let storageKey = "preferredVolumeUnit"

  /// oz where people measure in US customary units, ml everywhere else.
  public static var localeDefault: VolumeUnit {
    Locale.current.measurementSystem == .us ? .oz : .ml
  }

  var measureUnit: MeasureUnit {
    switch self {
    case .ml: .ml
    case .oz: .oz
    }
  }
}

/// An ingredient ready for `IngredientRow`: the quantity and unit split apart, already scaled and
/// converted. Scaling and conversion are RecipeKit's (`RecipeIngredient.scaled`,
/// `Measure.converted`); this only decides how the result reads.
struct IngredientQuantity: Equatable {
  var quantity: String
  var unit: String?

  /// - Parameters:
  ///   - servings: how many drinks to make; measured amounts are multiplied by it.
  ///   - volumeUnit: ml and oz amounts are shown in this unit. Bar spoons, teaspoons and counts
  ///     (dashes, leaves…) stay as written: "4.93 ml" of Angostura helps no one.
  init(_ ingredient: RecipeIngredient, servings: Int, volumeUnit: VolumeUnit) {
    switch ingredient.scaled(by: Double(servings)).amount {
    case nil:
      self.init(quantity: "", unit: nil)
    case .measured(let measure)?:
      self.init(measure, volumeUnit: volumeUnit)
    case .approximate(.few, let unit)?:
      self.init(quantity: "A few", unit: unit.map { Self.unitName($0, plural: true) })
    case .approximate(.splash, _)?:
      self.init(quantity: "Splash", unit: nil)
    case .approximate(.topUp, _)?:
      self.init(quantity: "Top up", unit: nil)
    case .approximate(.toTaste, _)?:
      self.init(quantity: "To taste", unit: nil)
    }
  }

  init(quantity: String, unit: String?) {
    self.quantity = quantity
    self.unit = unit
  }

  init(_ measure: Measure, volumeUnit: VolumeUnit) {
    var measure = measure
    if measure.unit == .ml || measure.unit == .oz,
      let converted = measure.converted(to: volumeUnit.measureUnit)
    {
      measure = converted
    }
    let isMillilitres = measure.unit == .ml
    func format(_ value: Double) -> String {
      isMillilitres ? Self.millilitres(value) : Self.fraction(value)
    }
    quantity =
      measure.upTo.map { "\(format(measure.value))–\(format($0))" } ?? format(measure.value)
    let plural = (measure.upTo ?? measure.value) > 1
    unit = Self.unitName(measure.unit, plural: plural)
  }

  /// "45", "67.5". Half millilitres only show up in scaled IBA specs (22.5 ml).
  static func millilitres(_ value: Double) -> String {
    let rounded = (value * 2).rounded() / 2
    return rounded.formatted(
      .number.precision(.fractionLength(0...1)).locale(Locale(identifier: "en_US")))
  }

  /// "¾", "1½", "⅛": what a jigger is marked in. Rounded to the nearest eighth below 1, the
  /// nearest quarter above.
  static func fraction(_ value: Double) -> String {
    let step = value < 1 ? 8.0 : 4.0
    var rounded = (value * step).rounded() / step
    if rounded == 0 { rounded = 1 / 8 }
    let whole = Int(rounded)
    let eighths = Int(((rounded - Double(whole)) * 8).rounded())
    let glyph = ["", "⅛", "¼", "⅜", "½", "⅝", "¾", "⅞"][eighths]
    return whole == 0 ? glyph : "\(whole)\(glyph)"
  }

  static func unitName(_ unit: MeasureUnit, plural: Bool) -> String {
    switch unit {
    case .teaspoon: "tsp"
    case .tablespoon: "tbsp"
    default: RecipeFormatting.unitName(unit, plural: plural)
    }
  }
}

/// Words for the detail screen.
enum RecipeDetailText {
  /// "Stirred · Rocks · Large cube" style eyebrow.
  static func eyebrow(_ recipe: Recipe) -> String {
    [technique(recipe.technique), glass(recipe.glass), ice(recipe.ice)].joined(separator: " · ")
  }

  static func technique(_ technique: Technique) -> String {
    switch technique {
    case .shake: "Shaken"
    case .stir: "Stirred"
    case .build: "Built"
    case .blend: "Blended"
    case .swizzle: "Swizzled"
    case .muddle: "Muddled"
    }
  }

  static func glass(_ glass: Glass) -> String {
    switch glass {
    case .cocktail: "Cocktail glass"
    case .rocks: "Rocks"
    case .doubleRocks: "Double rocks"
    case .highball: "Highball"
    case .flute: "Flute"
    case .wine: "Wine glass"
    case .goblet: "Goblet"
    case .hurricane: "Hurricane"
    case .copo: "Copo"
    case .tiki: "Tiki mug"
    case .julepCup: "Julep cup"
    case .copperMug: "Copper mug"
    case .irishCoffee: "Irish coffee glass"
    case .clayCup: "Clay cup"
    }
  }

  static func ice(_ ice: Ice) -> String {
    switch ice {
    case .none: "Up"
    case .cubes: "Cubed ice"
    case .crushed: "Crushed ice"
    case .cracked: "Cracked ice"
    case .pebble: "Pebble ice"
    }
  }

  /// Name, then any qualifiers ("molasses-based, not agricole · Optional").
  static func note(_ ingredient: RecipeIngredient) -> String? {
    let parts = [ingredient.note, ingredient.isOptional ? "Optional" : nil].compactMap { $0 }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  /// Plain text for the share sheet, at the quantities on screen.
  static func shareText(_ recipe: Recipe, servings: Int, volumeUnit: VolumeUnit) -> String {
    func line(_ ingredient: RecipeIngredient) -> String {
      let q = IngredientQuantity(ingredient, servings: servings, volumeUnit: volumeUnit)
      let amount = [q.quantity, q.unit].compactMap { $0 }.filter { !$0.isEmpty }
        .joined(separator: " ")
      return "• " + (amount.isEmpty ? ingredient.name : "\(amount) \(ingredient.name)")
    }
    var lines = [recipe.name + (servings > 1 ? " (×\(servings))" : ""), ""]
    lines += recipe.mixIngredients.map(line)
    if !recipe.garnishes.isEmpty {
      lines += ["", "Garnish"] + recipe.garnishes.map(line)
    }
    lines += [""] + recipe.steps.enumerated().map { "\($0.offset + 1). \($0.element)" }
    return lines.joined(separator: "\n")
  }
}

extension Artwork {
  /// The recipe's image, or a placeholder drawn for its glass until art lands (#13).
  static func recipe(_ recipe: Recipe) -> Artwork {
    if case .asset(let name)? = recipe.image { return .asset(name) }
    var art = PlaceholderArt(seed: recipe.id)
    art.glass =
      switch recipe.glass {
      case .rocks, .doubleRocks: .rocks
      case .cocktail, .flute, .wine, .goblet, .copo: .coupe
      case .highball, .hurricane, .tiki: .highball
      case .julepCup, .copperMug, .irishCoffee, .clayCup: .mug
      }
    return .placeholder(art)
  }
}
