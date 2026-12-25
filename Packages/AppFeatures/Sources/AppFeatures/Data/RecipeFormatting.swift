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
      text = ingredient.shownName()
    case .measured(let measure)?:
      text = "\(amount(measure)) \(ingredient.shownName())"
    case .approximate(let approx, let unit)?:
      switch approx {
      case .few:
        if let unit {
          text = String(
            localized: "A few \(unitName(unit, plural: true)) \(of(ingredient.shownName()))",
            bundle: .recipeWords,
            comment: """
              Ingredient line: unit (plural), then ingredient, e.g. A few drops Saline. In French \
              the ingredient comes with its "de" or "d'"
              """)
        } else {
          text = String(
            localized: "A few \(ingredient.shownName())", bundle: .recipeWords,
            comment: "Ingredient line")
        }
      case .splash:
        text = String(
          localized: "A splash of \(of(ingredient.shownName()))",
          bundle: .recipeWords,
          comment: "Ingredient line. In French the ingredient comes with its \"de\" or \"d'\"")
      case .topUp:
        text = String(
          localized: "\(ingredient.shownName()), to top up",
          bundle: .recipeWords,
          comment: "Ingredient line: the ingredient fills the glass to the top")
      case .toTaste:
        text = String(localized: "\(ingredient.shownName()), to taste", bundle: .recipeWords)
      }
    }
    if let note = ingredient.shownNote() { text += " (\(note))" }
    if ingredient.isOptional {
      text = String(
        localized: "\(text) (optional)", bundle: .recipeWords,
        comment: "Ingredient line, marked as optional")
    }
    return text
  }

  /// "30 ml", "6–8 leaves", "1 bar spoon".
  static func amount(_ measure: Measure) -> String {
    if measure.unit == .ml, VolumeUnit.metricInCentilitres {
      let cl = { (ml: Double) in number(ml / 10) }
      return "\(measure.upTo.map { "\(cl(measure.value))–\(cl($0))" } ?? cl(measure.value)) cl"
    }
    let value =
      measure.upTo.map { "\(number(measure.value))–\(number($0))" } ?? number(measure.value)
    let amount = measure.upTo ?? measure.value
    let plural = RecipeTranslations.current.language == "fr" ? amount >= 2 : amount != 1
    return "\(value) \(unitName(measure.unit, plural: plural))"
  }

  /// An ingredient after a measure: "Soda water" in English, "d'Eau gazeuse" or "de Gin" in French,
  /// where the catalog's French lines leave out the "de" ("Un filet %@", "Quelques %@ %@").
  static func of(_ name: String) -> String {
    RecipeTranslations.current.language == "fr" ? StepText.partitive(name) : name
  }

  /// "1.5", or "1,5" in French.
  static func number(_ value: Double) -> String {
    value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(amountLocale))
  }

  /// "1.5" whatever the locale: for text the app reads back (an imported line, the editor's field).
  static func plainNumber(_ value: Double) -> String {
    value.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US")))
  }

  static func unitName(_ unit: MeasureUnit, plural: Bool) -> String {
    switch unit {
    case .ml, .oz: unit.rawValue
    case .barSpoon:
      plural
        ? String(
          localized: "bar spoons", bundle: .recipeWords,
          comment: "Recipe unit, plural: 2 bar spoons")
        : String(
          localized: "bar spoon", bundle: .recipeWords,
          comment: "Recipe unit, singular: 1 bar spoon")
    case .teaspoon:
      plural
        ? String(
          localized: "teaspoons", bundle: .recipeWords, comment: "Recipe unit, plural: 2 teaspoons")
        : String(
          localized: "teaspoon", bundle: .recipeWords, comment: "Recipe unit, singular: 1 teaspoon")
    case .tablespoon:
      plural
        ? String(
          localized: "tablespoons", bundle: .recipeWords,
          comment: "Recipe unit, plural: 2 tablespoons")
        : String(
          localized: "tablespoon", bundle: .recipeWords,
          comment: "Recipe unit, singular: 1 tablespoon")
    case .dash:
      plural
        ? String(
          localized: "dashes", bundle: .recipeWords, comment: "Recipe unit, plural: 2 dashes")
        : String(localized: "dash", bundle: .recipeWords, comment: "Recipe unit, singular: 1 dash")
    case .drop:
      plural
        ? String(localized: "drops", bundle: .recipeWords, comment: "Recipe unit, plural: 2 drops")
        : String(localized: "drop", bundle: .recipeWords, comment: "Recipe unit, singular: 1 drop")
    case .piece:
      plural
        ? String(
          localized: "pieces", bundle: .recipeWords, comment: "Recipe unit, plural: 2 pieces")
        : String(
          localized: "piece", bundle: .recipeWords, comment: "Recipe unit, singular: 1 piece")
    case .cube:
      plural
        ? String(localized: "cubes", bundle: .recipeWords, comment: "Recipe unit, plural: 2 cubes")
        : String(localized: "cube", bundle: .recipeWords, comment: "Recipe unit, singular: 1 cube")
    case .leaf:
      plural
        ? String(
          localized: "leaves", bundle: .recipeWords, comment: "Recipe unit, plural: 2 leaves")
        : String(localized: "leaf", bundle: .recipeWords, comment: "Recipe unit, singular: 1 leaf")
    case .sprig:
      plural
        ? String(
          localized: "sprigs", bundle: .recipeWords, comment: "Recipe unit, plural: 2 sprigs")
        : String(
          localized: "sprig", bundle: .recipeWords, comment: "Recipe unit, singular: 1 sprig")
    case .slice:
      plural
        ? String(
          localized: "slices", bundle: .recipeWords, comment: "Recipe unit, plural: 2 slices")
        : String(
          localized: "slice", bundle: .recipeWords, comment: "Recipe unit, singular: 1 slice")
    case .wedge:
      plural
        ? String(
          localized: "wedges", bundle: .recipeWords, comment: "Recipe unit, plural: 2 wedges")
        : String(
          localized: "wedge", bundle: .recipeWords, comment: "Recipe unit, singular: 1 wedge")
    case .pinch:
      plural
        ? String(
          localized: "pinches", bundle: .recipeWords, comment: "Recipe unit, plural: 2 pinches")
        : String(
          localized: "pinch", bundle: .recipeWords, comment: "Recipe unit, singular: 1 pinch")
    }
  }

  static func name(_ spirit: BaseSpirit) -> String {
    switch spirit {
    case .gin:
      String(localized: "Gin", bundle: .recipeWords, comment: "Base spirit: filter chip, subtitle")
    case .vodka:
      String(
        localized: "Vodka", bundle: .recipeWords, comment: "Base spirit: filter chip, subtitle")
    case .rum:
      String(localized: "Rum", bundle: .recipeWords, comment: "Base spirit: filter chip, subtitle")
    case .rhumAgricole:
      String(
        localized: "Rhum agricole", bundle: .recipeWords,
        comment: "Base spirit: filter chip, subtitle")
    case .cachaca:
      String(
        localized: "Cachaça", bundle: .recipeWords, comment: "Base spirit: filter chip, subtitle")
    case .tequila:
      String(
        localized: "Tequila", bundle: .recipeWords, comment: "Base spirit: filter chip, subtitle")
    case .mezcal:
      String(
        localized: "Mezcal", bundle: .recipeWords, comment: "Base spirit: filter chip, subtitle")
    case .whiskey:
      String(
        localized: "Whiskey", bundle: .recipeWords, comment: "Base spirit: filter chip, subtitle")
    case .scotch:
      String(
        localized: "Scotch", bundle: .recipeWords, comment: "Base spirit: filter chip, subtitle")
    case .brandy:
      String(
        localized: "Brandy", bundle: .recipeWords, comment: "Base spirit: filter chip, subtitle")
    case .pisco:
      String(
        localized: "Pisco", bundle: .recipeWords, comment: "Base spirit: filter chip, subtitle")
    case .grappa:
      String(
        localized: "Grappa", bundle: .recipeWords, comment: "Base spirit: filter chip, subtitle")
    case .aguardiente:
      String(
        localized: "Aguardiente", bundle: .recipeWords,
        comment: "Base spirit: filter chip, subtitle")
    case .bitterOrLiqueur:
      String(
        localized: "Bitter/liqueur", bundle: .recipeWords,
        comment: "Base spirit: filter chip, subtitle")
    case .wine:
      String(localized: "Wine", bundle: .recipeWords, comment: "Base spirit: filter chip, subtitle")
    }
  }

  /// "IBA", "Classic", "Mine": where a recipe comes from, for the Source filter and detail footer.
  static func name(_ source: RecipeSource) -> String {
    switch source {
    case .iba: "IBA"
    case .classic:
      String(
        localized: "Classic", bundle: .recipeWords,
        comment: "Recipe source: a classic not on the IBA list")
    case .user:
      String(
        localized: "Mine", bundle: .recipeWords, comment: "Recipe source: recipes the user wrote")
    }
  }

  static func name(_ technique: Technique) -> String {
    switch technique {
    case .shake:
      String(
        localized: "Shake", bundle: .recipeWords,
        comment: "Technique, as a noun or verb: how the drink is mixed")
    case .stir:
      String(
        localized: "Stir", bundle: .recipeWords,
        comment: "Technique, as a noun or verb: how the drink is mixed")
    case .build:
      String(
        localized: "Build", bundle: .recipeWords,
        comment: "Technique, as a noun or verb: how the drink is mixed")
    case .blend:
      String(
        localized: "Blend", bundle: .recipeWords,
        comment: "Technique, as a noun or verb: how the drink is mixed")
    case .swizzle:
      String(
        localized: "Swizzle", bundle: .recipeWords,
        comment: "Technique, as a noun or verb: how the drink is mixed")
    case .muddle:
      String(
        localized: "Muddle", bundle: .recipeWords,
        comment: "Technique, as a noun or verb: how the drink is mixed")
    }
  }

  /// "Shaken", "Stirred": the technique as a card eyebrow.
  static func participle(_ technique: Technique) -> String {
    switch technique {
    case .shake:
      String(
        localized: "Shaken", bundle: .recipeWords,
        comment: "Technique, past participle: card eyebrow")
    case .stir:
      String(
        localized: "Stirred", bundle: .recipeWords,
        comment: "Technique, past participle: card eyebrow")
    case .build:
      String(
        localized: "Built", bundle: .recipeWords,
        comment: "Technique, past participle: card eyebrow")
    case .blend:
      String(
        localized: "Blended", bundle: .recipeWords,
        comment: "Technique, past participle: card eyebrow")
    case .swizzle:
      String(
        localized: "Swizzled", bundle: .recipeWords,
        comment: "Technique, past participle: card eyebrow")
    case .muddle:
      String(
        localized: "Muddled", bundle: .recipeWords,
        comment: "Technique, past participle: card eyebrow")
    }
  }

  static func name(_ glass: Glass) -> String {
    switch glass {
    case .cocktail:
      String(
        localized: "Cocktail glass", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .rocks:
      String(localized: "Rocks glass", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .doubleRocks:
      String(localized: "Double rocks", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .highball:
      String(localized: "Highball", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .flute:
      String(localized: "Flute", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .wine:
      String(localized: "Wine", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .goblet:
      String(localized: "Goblet", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .hurricane:
      String(localized: "Hurricane", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .copo:
      String(localized: "Copo", bundle: .recipeWords, comment: "Glass a drink is served in")
    case .tiki:
      String(localized: "Tiki", bundle: .recipeWords, comment: "Glass a drink is served in")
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

  static func name(_ flavor: FlavorProfile) -> String {
    switch flavor {
    case .sour:
      String(localized: "Sour", bundle: .recipeWords, comment: "Flavour profile, as a filter chip")
    case .sweet:
      String(localized: "Sweet", bundle: .recipeWords, comment: "Flavour profile, as a filter chip")
    case .bitter:
      String(
        localized: "Bitter", bundle: .recipeWords, comment: "Flavour profile, as a filter chip")
    case .herbal:
      String(
        localized: "Herbal", bundle: .recipeWords, comment: "Flavour profile, as a filter chip")
    case .fruity:
      String(
        localized: "Fruity", bundle: .recipeWords, comment: "Flavour profile, as a filter chip")
    case .citrus:
      String(
        localized: "Citrus", bundle: .recipeWords, comment: "Flavour profile, as a filter chip")
    case .tropical:
      String(
        localized: "Tropical", bundle: .recipeWords, comment: "Flavour profile, as a filter chip")
    case .creamy:
      String(
        localized: "Creamy", bundle: .recipeWords, comment: "Flavour profile, as a filter chip")
    case .spicy:
      String(localized: "Spicy", bundle: .recipeWords, comment: "Flavour profile, as a filter chip")
    case .smoky:
      String(localized: "Smoky", bundle: .recipeWords, comment: "Flavour profile, as a filter chip")
    case .coffee:
      String(
        localized: "Coffee", bundle: .recipeWords, comment: "Flavour profile, as a filter chip")
    case .floral:
      String(
        localized: "Floral", bundle: .recipeWords, comment: "Flavour profile, as a filter chip")
    case .spiritForward:
      String(
        localized: "Spirit-forward", bundle: .recipeWords,
        comment: "Flavour profile, as a filter chip")
    case .refreshing:
      String(
        localized: "Refreshing", bundle: .recipeWords, comment: "Flavour profile, as a filter chip")
    case .sparkling:
      String(
        localized: "Sparkling", bundle: .recipeWords, comment: "Flavour profile, as a filter chip")
    }
  }
}
