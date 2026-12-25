import RecipeKit
import SwiftUI

/// A method step with its quantities inline, so nobody scrolls back up to the ingredients
/// (journey 3, `docs/user-journeys.md`): "Pour in the **30 ml gin**, **30 ml Campari** and…".
///
/// Each `{index:label}` tag gets its ingredient's quantity at the chosen servings and unit:
/// - Volumes, dashes, drops and pinches lead the label: "30 ml gin", "2 dashes bitters".
/// - Counts read as you'd say them: "6 mint leaves", "10 basil leaves", "1 lime".
/// - Vague amounts (top up, splash, to taste, a few) and garnishes keep the label alone: the step's
///   own words already say how much ("Add a splash of soda").
/// - A quantity shows at an ingredient's first mention in the method only ("Muddle until the sugar
///   dissolves" doesn't repeat "1 sugar cube").
enum StepText {
  enum Part: Equatable {
    case text(String)
    /// A tagged ingredient, with its quantity when the step should show one.
    case ingredient(String, pour: Pour?)
  }

  struct Pour: Equatable {
    /// The ingredient's index in the recipe.
    var ingredient: Int
    var quantity: String
    /// Before the label ("ml" in "30 ml gin"), or `nil`.
    var unit: String?
    /// A count noun the label lacks, after it: "leaves" in "10 basil leaves".
    var noun: String?
  }

  /// Every step of `recipe`, split into parts.
  static func parts(_ recipe: Recipe, servings: Int, volumeUnit: VolumeUnit) -> [[Part]] {
    parts(recipe, quantities: RecipeQuantities(recipe, servings: servings, volumeUnit: volumeUnit))
  }

  static func parts(_ recipe: Recipe, quantities: RecipeQuantities) -> [[Part]] {
    var mentioned: Set<Int> = []
    let translations = RecipeTranslations.current
    let french = translations.language == "fr" && translations.entry(for: recipe)?.steps != nil
    return recipe.shownSteps(translations).map { step in
      recipe.stepSegments(step).map { segment in
        switch segment {
        case .text(let text):
          return .text(text)
        case .ingredient(let index, let label):
          guard mentioned.insert(index).inserted else { return .ingredient(label, pour: nil) }
          let q = quantities[recipe.ingredients[index]]
          if let guide = q.topUpGuide {
            return .ingredient(
              String(
                localized: "\(label) (about \(guide))",
                bundle: .recipeWords,
                comment: "Ingredient in a method step, with a guide amount: soda (about 6 oz)"),
              pour: nil)
          }
          if french { return frenchIngredient(index, of: recipe, label: label, quantity: q) }
          return .ingredient(label, pour: pour(index, of: recipe, label: label, quantity: q))
        }
      }
    }
  }

  static func pour(
    _ index: Int, of recipe: Recipe, label: String, quantity q: IngredientQuantity
  ) -> Pour? {
    let ingredient = recipe.ingredients[index]
    guard !ingredient.isGarnish, case .measured(let measure)? = ingredient.amount else {
      return nil
    }
    guard let stem = countStem(measure.unit) else {
      return Pour(ingredient: index, quantity: q.quantity, unit: q.unit)
    }
    // A piece is just the thing ("1 lime"); other counts add their noun unless the label has it.
    let hasNoun = stem.isEmpty || label.localizedCaseInsensitiveContains(stem)
    return Pour(ingredient: index, quantity: q.quantity, unit: nil, noun: hasNoun ? nil : q.unit)
  }

  /// A tagged ingredient in a French step. Its label carries the article the sentence needs
  /// without a quantity ("Verser {0:le gin}", "jusqu'à ce que {1:le sucre} fonde"); with one, the
  /// article gives way to the measure: "3 cl de gin", "2 traits d'Angostura",
  /// "8 feuilles de menthe", "1 morceau de sucre".
  static func frenchIngredient(
    _ index: Int, of recipe: Recipe, label: String, quantity q: IngredientQuantity
  ) -> Part {
    let ingredient = recipe.ingredients[index]
    guard !ingredient.isGarnish, case .measured(let measure)? = ingredient.amount else {
      return .ingredient(label, pour: nil)
    }
    let name = withoutArticle(label)
    if let stems = frenchCountStems(measure.unit) {
      // A count: the thing itself ("1 citron vert", "1 morceau de sucre"), or its noun first.
      let hasNoun = stems.isEmpty || stems.contains { name.localizedCaseInsensitiveContains($0) }
      return .ingredient(
        hasNoun ? name : partitive(name),
        pour: Pour(ingredient: index, quantity: q.quantity, unit: hasNoun ? nil : q.unit))
    }
    return .ingredient(
      partitive(name), pour: Pour(ingredient: index, quantity: q.quantity, unit: q.unit))
  }

  /// "le gin" → "gin", "l'Aperol" → "Aperol".
  static func withoutArticle(_ label: String) -> String {
    for article in ["le ", "la ", "les ", "l'", "l’"]
    where label.lowercased().hasPrefix(article) && label.count > article.count {
      return String(label.dropFirst(article.count))
    }
    return label
  }

  /// "de gin", "d'Aperol", "d'eau gazeuse". A no-break space keeps "de" with its ingredient.
  static func partitive(_ name: String) -> String {
    let first = name.prefix(1).folding(options: .diacriticInsensitive, locale: nil).lowercased()
    return "aeiouyh".contains(first) && !first.isEmpty ? "d'\(name)" : "de\u{00A0}\(name)"
  }

  /// The words a French label uses for a count unit (empty for a piece), or `nil` for a measure.
  private static func frenchCountStems(_ unit: MeasureUnit) -> [String]? {
    switch unit {
    case .piece: []
    case .cube: ["morceau", "cube"]
    case .leaf: ["feuille"]
    case .sprig: ["brin"]
    case .slice: ["rondelle", "tranche"]
    case .wedge: ["quartier"]
    case .ml, .oz, .barSpoon, .teaspoon, .tablespoon, .dash, .drop, .pinch: nil
    }
  }

  /// The noun stem of a count unit ("" for a piece), or `nil` for a measure.
  private static func countStem(_ unit: MeasureUnit) -> String? {
    switch unit {
    case .piece: ""
    case .cube: "cube"
    case .leaf: "lea"
    case .sprig: "sprig"
    case .slice: "slice"
    case .wedge: "wedge"
    case .ml, .oz, .barSpoon, .teaspoon, .tablespoon, .dash, .drop, .pinch: nil
    }
  }

  /// The step as plain words, for VoiceOver and the share sheet.
  static func plain(_ parts: [Part]) -> String {
    parts.map { part in
      switch part {
      case .text(let text): text
      case .ingredient(let label, nil): label
      case .ingredient(let label, let pour?):
        ([pour.quantity, pour.unit, label, pour.noun].compactMap { $0 }).joined(separator: " ")
      }
    }.joined()
  }

  /// The step as styled text. The quantity and its unit are set in tungsten and joined to the
  /// ingredient with no-break spaces, so "30 ml gin" never wraps apart; the ingredient is a
  /// weight up from the step.
  static func text(_ parts: [Part], quantityFont: Font, unitFont: Font) -> Text {
    parts.reduce(Text(verbatim: "")) { text, part in
      switch part {
      case .text(let string):
        return Text("\(text)\(Text(verbatim: string))")
      case .ingredient(let label, let pour):
        let name = Text(verbatim: label).fontWeight(.semibold)
        guard let pour else { return Text("\(text)\(name)") }
        let quantity = Text(verbatim: pour.quantity).font(quantityFont)
          .foregroundStyle(Color.accent)
        let unit = Text(verbatim: pour.unit.map { "\u{202F}\($0)\u{00A0}" } ?? "\u{00A0}")
          .font(unitFont).foregroundStyle(Color.accent)
        let noun = Text(verbatim: pour.noun.map { " \($0)" } ?? "").fontWeight(.semibold)
        return Text("\(text)\(quantity)\(unit)\(name)\(noun)")
      }
    }
  }
}

/// A method step with its quantities inline, sized like `TextStyle.step` and scaled with Dynamic
/// Type: the quantity in the quantity face (`TextStyle.quantity`, the art style's), the unit small.
struct InlineStepText: View {
  let parts: [StepText.Part]
  @ScaledMetric private var size: CGFloat

  /// - Parameter size: the step's text size before Dynamic Type; `TextStyle.step`'s by default.
  init(parts: [StepText.Part], size: CGFloat = TextStyle.step.size) {
    self.parts = parts
    _size = ScaledMetric(wrappedValue: size, relativeTo: .title3)
  }

  var body: some View {
    StepText.text(
      parts, quantityFont: font(.quantity, scale: 1.05), unitFont: font(.unit, scale: 0.62)
    )
    .font(TextStyle.step.font(size: size))
    .lineSpacing(size * 0.1)
  }

  /// `style` in the current art style, at `scale` × the step's size. Riso's condensed face is
  /// set at the same size as New York here: its own larger sizes are for numerals standing alone.
  private func font(_ style: TextStyle, scale: CGFloat) -> Font {
    style.skinned(Skin.current).font(size: size * scale)
  }
}
