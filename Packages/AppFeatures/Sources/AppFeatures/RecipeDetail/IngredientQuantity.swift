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

  /// What the unit is called on screen: metric reads in centilitres in French, as French bars,
  /// bottles and cocktail books do ("4 cl de gin"); the stored preference stays ml or oz.
  var title: String {
    switch self {
    case .ml: Self.metricInCentilitres ? "cl" : "ml"
    case .oz: "oz"
    }
  }

  /// The other unit's name, for "Show in oz".
  var other: VolumeUnit { self == .ml ? .oz : .ml }

  static var metricInCentilitres: Bool { RecipeTranslations.current.language == "fr" }
}

/// Amounts follow the app's language, not the region: "22.5 ml" in English, "2,25 cl" in French.
/// The words around them are in that language, and tests and snapshots read the same anywhere.
var amountLocale: Locale {
  Locale(identifier: RecipeTranslations.current.language == "fr" ? "fr_FR" : "en_US")
}

/// Whether a count reads as plural: from 2 in French ("1,5 trait"), above 1 in English.
func isPluralAmount(_ value: Double) -> Bool {
  RecipeTranslations.current.language == "fr" ? value >= 2 : value > 1
}

/// An ingredient ready for `IngredientRow`: the quantity and unit split apart, already scaled and
/// converted. Scaling and conversion are RecipeKit's (`RecipeIngredient.scaled`,
/// `Measure.converted`); this only decides how the result reads.
struct IngredientQuantity: Equatable {
  var quantity: String
  var unit: String?
  /// Flexible mixer amount for the chosen batch, e.g. "6 oz".
  var topUpGuide: String?

  func line(for name: String) -> String {
    if let topUpGuide {
      return String(
        localized: "Top up with \(name) (about \(topUpGuide))",
        bundle: .recipeWords,
        comment: "Ingredient line: fill the glass with the mixer; the amount is a guide, e.g. 6 oz")
    }
    return text.isEmpty ? name : "\(text) \(name)"
  }

  var text: String {
    [quantity, unit].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
  }

  /// For a single line in isolation. Use RecipeQuantities for a whole recipe.
  /// - Parameters:
  ///   - servings: how many drinks to make; measured amounts are multiplied by it.
  ///   - volumeUnit: ml and oz amounts, and teaspoons/tablespoons of a liquid, are shown in this
  ///     unit. Bar spoons, spoons of something dry (sugar) and counts (dashes, leaves…) stay as
  ///     written: "4.93 ml" of Angostura helps no one.
  init(_ ingredient: RecipeIngredient, servings: Int, volumeUnit: VolumeUnit) {
    switch ingredient.scaled(by: Double(servings)).amount {
    case nil:
      self.init(quantity: "", unit: nil)
    case .measured(let measure)?:
      if measure.followsVolumeUnit(for: ingredient.name),
        let converted = measure.converted(to: volumeUnit.measureUnit)
      {
        self.init(converted)
      } else {
        self.init(measure)
      }
    case .approximate(.few, let unit)?:
      self.init(
        quantity: String(
          localized: "A few", bundle: .recipeWords,
          comment: "Ingredient amount column, e.g. A few drops"),
        unit: unit.map { Self.unitName($0, plural: true) })
    case .approximate(.splash, _)?:
      self.init(
        quantity: String(
          localized: "Splash", bundle: .recipeWords,
          comment: "Ingredient amount column: a splash of it"),
        unit: nil)
    case .approximate(.topUp, _)?:
      self.init(quantity: Self.topUp, unit: nil)
    case .approximate(.toTaste, _)?:
      self.init(
        quantity: String(
          localized: "To taste", bundle: .recipeWords, comment: "Ingredient amount column"),
        unit: nil)
    }
  }

  init(quantity: String, unit: String?, topUpGuide: String? = nil) {
    self.quantity = quantity
    self.unit = unit
    self.topUpGuide = topUpGuide
  }

  init(_ measure: Measure) {
    let isMillilitres = measure.unit == .ml
    let centilitres = isMillilitres && VolumeUnit.metricInCentilitres
    func format(_ value: Double) -> String {
      if centilitres { return Self.centilitres(value) }
      return isMillilitres ? Self.millilitres(value) : Self.fraction(value)
    }
    quantity =
      measure.upTo.map { "\(format(measure.value))–\(format($0))" } ?? format(measure.value)
    unit =
      centilitres
      ? "cl" : Self.unitName(measure.unit, plural: isPluralAmount(measure.upTo ?? measure.value))
  }

  /// The amount column of a mixer that fills the glass.
  static var topUp: String {
    String(
      localized: "Top up", bundle: .recipeWords,
      comment: "Ingredient amount column: fill the glass with it")
  }

  /// Words that make an ingredient measured dry or solid, by the spoon: "White cane sugar",
  /// "Powdered sugar", "Butter". Syrups are liquid ("Honey syrup", "Sugar syrup").
  private static let dryWords = [
    "sugar", "salt", "powder", "cinnamon", "nutmeg", "pepper", "butter",
  ]

  static func isDry(_ name: String) -> Bool {
    let name = name.lowercased()
    return !name.contains("syrup") && dryWords.contains { name.contains($0) }
  }

  /// "45", "67.5" ("67,5" in French). Half millilitres only show up in
  /// scaled IBA specs (22.5 ml).
  static func millilitres(_ value: Double) -> String {
    let rounded = (value * 2).rounded() / 2
    return rounded.formatted(
      .number.precision(.fractionLength(0...1)).grouping(.never).locale(amountLocale))
  }

  /// "4,5", "2,25", "0,75": a millilitre amount in centilitres, to the half millilitre.
  static func centilitres(_ value: Double) -> String {
    let rounded = (value * 2).rounded() / 2
    return (rounded / 10).formatted(
      .number.precision(.fractionLength(0...2)).grouping(.never).locale(amountLocale))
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
    case .teaspoon:
      String(localized: "tsp", bundle: .recipeWords, comment: "Unit abbreviation: teaspoon(s)")
    case .tablespoon:
      String(localized: "tbsp", bundle: .recipeWords, comment: "Unit abbreviation: tablespoon(s)")
    default: RecipeFormatting.unitName(unit, plural: plural)
    }
  }
}

/// Words for the detail screen.
enum RecipeDetailText {
  /// "Stirred · Rocks · Large cube" style eyebrow.
  static func eyebrow(_ recipe: Recipe) -> String {
    [RecipeFormatting.participle(recipe.technique), glass(recipe.glass), ice(recipe.ice)].joined(
      separator: " · ")
  }

  static func glass(_ glass: Glass) -> String {
    switch glass {
    case .cocktail:
      String(
        localized: "Cocktail glass", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .rocks:
      String(localized: "Rocks", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .doubleRocks:
      String(localized: "Double rocks", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .highball:
      String(localized: "Highball", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .flute:
      String(localized: "Flute", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .wine:
      String(localized: "Wine glass", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .goblet:
      String(localized: "Goblet", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .hurricane:
      String(localized: "Hurricane", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .copo:
      String(localized: "Copo", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .tiki:
      String(localized: "Tiki mug", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .julepCup:
      String(localized: "Julep cup", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .copperMug:
      String(localized: "Copper mug", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .irishCoffee:
      String(
        localized: "Irish coffee glass", bundle: .recipeWords, comment: "Glass a drink is served in"
      )
    case .clayCup:
      String(localized: "Clay cup", bundle: .recipeWords, comment: "Glass a drink is served in")
    }
  }

  static func ice(_ ice: Ice) -> String {
    switch ice {
    case .none: String(localized: "Up", bundle: .recipeWords, comment: "Ice: served without ice")
    case .cubes:
      String(localized: "Cubed ice", bundle: .recipeWords, comment: "How a drink is iced")
    case .crushed:
      String(localized: "Crushed ice", bundle: .recipeWords, comment: "How a drink is iced")
    case .cracked:
      String(localized: "Cracked ice", bundle: .recipeWords, comment: "How a drink is iced")
    case .pebble:
      String(localized: "Pebble ice", bundle: .recipeWords, comment: "How a drink is iced")
    }
  }

  /// Name, then any qualifiers ("molasses-based, not agricole · Optional").
  static func note(_ ingredient: RecipeIngredient, quantity: IngredientQuantity) -> String? {
    let guide = quantity.topUpGuide.map {
      String(
        localized: "About \($0)", bundle: .recipeWords,
        comment: "Ingredient note: a guide amount, e.g. About 6 oz")
    }
    let optional =
      ingredient.isOptional
      ? String(
        localized: "Optional", bundle: .recipeWords,
        comment: "Ingredient note: the ingredient can be left out")
      : nil
    let parts = [guide, ingredient.shownNote(), optional].compactMap { $0 }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  /// Plain text for the share sheet, at the quantities on screen.
  static func shareText(_ recipe: Recipe, servings: Int, volumeUnit: VolumeUnit) -> String {
    let quantities = RecipeQuantities(recipe, servings: servings, volumeUnit: volumeUnit)
    func line(_ ingredient: RecipeIngredient) -> String {
      "• " + quantities[ingredient].line(for: ingredient.shownName())
    }
    var lines = [recipe.shownName() + (servings > 1 ? " (×\(servings))" : ""), ""]
    lines += recipe.mixIngredients.map(line)
    if !recipe.garnishes.isEmpty {
      lines +=
        [
          "",
          String(
            localized: "Garnish", bundle: .recipeWords,
            comment: "Share text: heading over the garnishes"),
        ]
        + recipe.garnishes.map(line)
    }
    lines +=
      [""] + recipe.shownPlainTextSteps().enumerated().map { "\($0.offset + 1). \($0.element)" }
    return lines.joined(separator: "\n")
  }
}
