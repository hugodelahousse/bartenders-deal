import CatalogKit
import Foundation
import RecipeKit

/// What the recipe editor edits: a recipe's fields as form-friendly values (quantities as text,
/// lines with stable IDs for reordering). `recipe()` turns it back into a `Recipe`.
struct RecipeDraft: Equatable {
  enum Mode: Equatable {
    /// A new recipe from scratch.
    case new
    /// A user copy of another recipe (`base.remixedFrom` is the parent).
    case remix(of: RecipeID)
    /// Editing a user recipe in place.
    case edit
  }

  /// One ingredient or garnish line.
  struct Line: Identifiable, Equatable {
    let id: UUID
    var name: String
    /// "30", "22.5", "1 1/2", "¾", "6–8". Ignored for approximate units.
    var quantity: String
    var unit: LineUnit
    /// Kept from the source line so remixing doesn't lose it.
    var note: String?
    var isOptional: Bool
    /// A highball's mixer, shown in ounces. Saved in ml until the user changes the amount, so the
    /// recipe page still says "Top up" (`RecipeQuantities`).
    fileprivate var flexible: Flexible?

    fileprivate struct Flexible: Equatable {
      let quantity: String
      let saved: Measure
    }

    init(
      id: UUID = UUID(), name: String = "", quantity: String = "", unit: LineUnit = .measure(.ml),
      note: String? = nil, isOptional: Bool = false
    ) {
      self.id = id
      self.name = name
      self.quantity = quantity
      self.unit = unit
      self.note = note
      self.isOptional = isOptional
    }
  }

  struct Step: Identifiable, Equatable {
    let id: UUID
    var text: String

    init(id: UUID = UUID(), text: String = "") {
      self.id = id
      self.text = text
    }
  }

  let mode: Mode
  /// What a new ingredient line is measured in (`startLines(in:)`).
  private(set) var newLineUnit: MeasureUnit = .ml
  /// The recipe the draft started from: its ID, source, tags and anything the form doesn't show
  /// carry over.
  let base: Recipe
  var name: String
  var summary: String
  var technique: Technique
  var glass: Glass
  var ice: Ice
  var ingredients: [Line]
  var garnishes: [Line]
  var steps: [Step]
  /// How it tastes, as the user says. `nil` until they set it: the editor shows a guess from the
  /// ingredients meanwhile, which is never saved as theirs.
  var taste: RecipeTaste?

  /// A field the free-text parser guessed; the editor highlights it until the user edits it.
  enum UncertainField: Hashable {
    case name, technique, glass, ice, steps
    case line(UUID)
  }

  /// Fields to highlight for review (drafts from `RecipeDraftParser`).
  var uncertain: Set<UncertainField> = []
  /// Saved as a note on the recipe when it's saved: text the parser couldn't place.
  var pendingNote: String?
  /// Shown above the form, e.g. why the text wasn't filled in automatically.
  var notice: String?
  /// Wrap ingredient mentions in steps as `{index:label}` tags when saving. Only for drafts read
  /// from free text: their steps have never had tags to lose.
  var tagsIngredientsInSteps = false
  /// The free text the draft came from; Cancel asks before throwing it away.
  var sourceText: String?
  /// The page the recipe was read from (`RecipeURLImporter`), credited on the saved recipe.
  var sourceURL: URL?

  init(mode: Mode, recipe: Recipe) {
    self.mode = mode
    base = recipe
    name = recipe.name
    summary = recipe.shownSummary()
    technique = recipe.technique
    glass = recipe.glass
    ice = recipe.ice
    ingredients = recipe.mixIngredients.map(Line.init)
    garnishes = recipe.garnishes.map(Line.init)
    steps = recipe.shownPlainTextSteps().map { Step(text: $0) }
    taste = recipe.taste
    sourceURL = recipe.sourceURL
  }

  /// A blank recipe with one empty ingredient and step to start typing into.
  static func new(id: RecipeID = UserRecipes.newID()) -> RecipeDraft {
    var draft = RecipeDraft(mode: .new, recipe: .newUserRecipe(id: id))
    draft.ingredients = [Line()]
    draft.steps = [Step()]
    return draft
  }

  /// New ingredient lines start in this unit: the one the user reads recipes in. Lines with
  /// anything typed keep theirs.
  mutating func startLines(in unit: MeasureUnit) {
    for index in ingredients.indices where isUntouched(ingredients[index]) {
      ingredients[index].unit = .measure(unit)
    }
    newLineUnit = unit
  }

  /// Whether an ingredient line is still as blank as it was added.
  func isUntouched(_ line: Line) -> Bool {
    line.trimmedName.isEmpty
      && line.quantity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      && line.unit == .measure(newLineUnit) && line.note == nil && !line.isOptional
  }

  /// A new recipe filled in from free text, its guesses marked for review.
  init(parsed: ParsedRecipe, id: RecipeID = UserRecipes.newID()) {
    var recipe = parsed.recipe(id: id)
    recipe.steps = parsed.steps
    self.init(mode: .new, recipe: recipe)
    if ingredients.isEmpty { ingredients = [Line()] }
    if steps.isEmpty { steps = [Step()] }
    for field in parsed.uncertain {
      switch field {
      case .name: uncertain.insert(.name)
      case .technique: uncertain.insert(.technique)
      case .glass: uncertain.insert(.glass)
      case .ice: uncertain.insert(.ice)
      case .steps: uncertain.insert(.steps)
      case .ingredient(let index) where ingredients.indices.contains(index):
        uncertain.insert(.line(ingredients[index].id))
      case .garnish(let index) where garnishes.indices.contains(index):
        uncertain.insert(.line(garnishes[index].id))
      default: break
      }
    }
    if !parsed.notes.isEmpty { pendingNote = parsed.notes.joined(separator: "\n") }
    tagsIngredientsInSteps = true
    sourceText = parsed.sourceText
  }

  /// A new recipe read from a web page: every guess marked for review, the page as its source.
  init(imported: RecipeURLImporter.Imported, id: RecipeID = UserRecipes.newID()) {
    self.init(parsed: imported.recipe, id: id)
    sourceURL = imported.url
  }

  /// The model can't run: a blank recipe with the text as its description, and why.
  static func freeformFallback(
    text: String, reason: String? = nil, id: RecipeID = UserRecipes.newID()
  ) -> RecipeDraft {
    var draft = RecipeDraft.new(id: id)
    draft.summary = text.trimmingCharacters(in: .whitespacesAndNewlines)
    draft.notice = reason
    draft.sourceText = text
    return draft
  }

  /// A copy of `parent` that links back to it. Its pours open as the recipe page shows them in
  /// `unit`; without one they stay as written.
  static func remix(
    of parent: Recipe, id: RecipeID = UserRecipes.newID(), in unit: VolumeUnit? = nil
  ) -> RecipeDraft {
    var draft = RecipeDraft(mode: .remix(of: parent.id), recipe: parent.remix(id: id))
    guard let unit else { return draft }
    let quantities = RecipeQuantities(parent, volumeUnit: unit)
    for (index, ingredient) in parent.mixIngredients.enumerated() {
      draft.ingredients[index].show(ingredient, as: quantities, in: unit)
    }
    return draft
  }

  /// Editing a user recipe, in the units it was saved with. For someone reading in ounces, that
  /// includes a remixed highball's mixer, which they saw in ounces.
  static func edit(_ recipe: Recipe, in unit: VolumeUnit? = nil) -> RecipeDraft {
    var draft = RecipeDraft(mode: .edit, recipe: recipe)
    guard unit == .oz, recipe.mixIngredients.contains(where: { $0.amount?.measure?.unit == .oz }),
      let mixer = RecipeQuantities(recipe, volumeUnit: .oz).mixer,
      let index = recipe.mixIngredients.firstIndex(of: mixer.ingredient)
    else { return draft }
    draft.ingredients[index].showFlexible(mixer.guide, saving: mixer.ingredient.amount?.measure)
    return draft
  }

  var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

  /// The taste the app would guess from the ingredients so far: the taste input's suggestion.
  var suggestedTaste: RecipeTaste? {
    DrinkTaste.estimate(of: recipe()).map(RecipeTaste.init)
  }

  /// A name and at least one named ingredient.
  var canSave: Bool {
    !trimmedName.isEmpty && ingredients.contains { !$0.trimmedName.isEmpty }
  }

  /// The recipe as it would be saved. Blank lines and steps are dropped.
  func recipe() -> Recipe {
    var recipe = base
    recipe.name = trimmedName
    recipe.summary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
    recipe.technique = technique
    recipe.glass = glass
    recipe.ice = ice
    let mix = ingredients.compactMap { $0.ingredient(isGarnish: false) }
    recipe.ingredients = mix + garnishes.compactMap { $0.ingredient(isGarnish: true) }
    recipe.steps = steps.map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
    if tagsIngredientsInSteps {
      recipe.steps = StepTagger.tag(recipe.steps, ingredients: recipe.ingredients)
    }
    recipe.sourceURL = sourceURL
    recipe.taste = taste.flatMap { $0.isEmpty ? nil : $0 }
    let spirits = BaseSpirit.detect(in: mix.map(\.name))
    if !spirits.isEmpty || mode == .new { recipe.tags.baseSpirits = spirits }
    return recipe
  }
}

/// How a line is measured: a unit for a typed quantity, or an amount that has none.
enum LineUnit: Hashable, Identifiable {
  case measure(MeasureUnit)
  case approximate(Approximation, MeasureUnit?)
  /// No amount (most garnishes).
  case none

  var id: Self { self }

  var takesQuantity: Bool { if case .measure = self { true } else { false } }

  /// What the unit menu offers, in order.
  static let choices: [LineUnit] =
    MeasureUnit.allCases.map { .measure($0) } + [
      .approximate(.few, .dash), .approximate(.few, .drop), .approximate(.splash, nil),
      .approximate(.topUp, nil), .approximate(.toTaste, nil), .none,
    ]

  var title: String {
    switch self {
    case .measure(let unit): RecipeFormatting.unitName(unit, plural: true)
    case .approximate(.few, let unit?):
      String(
        localized: "a few \(RecipeFormatting.unitName(unit, plural: true))",
        comment: "Editor unit menu; the placeholder is a plural unit, e.g. \"a few dashes\"")
    case .approximate(.few, nil):
      String(localized: "a few", comment: "Editor unit menu: an approximate amount")
    case .approximate(.splash, _):
      String(localized: "a splash", comment: "Editor unit menu: an approximate amount")
    case .approximate(.topUp, _):
      String(localized: "top up", comment: "Editor unit menu: fill the glass with this mixer")
    case .approximate(.toTaste, _):
      String(localized: "to taste", comment: "Editor unit menu: an approximate amount")
    case .none: String(localized: "no amount", comment: "Editor unit menu: a line without amount")
    }
  }

  /// Short form for the line's unit button.
  var shortTitle: String {
    switch self {
    case .measure(let unit): RecipeFormatting.unitName(unit, plural: true)
    case .none: "—"
    default: title
    }
  }
}

extension RecipeDraft.Line {
  init(_ ingredient: RecipeIngredient) {
    switch ingredient.amount {
    case .measured(let measure)?:
      self.init(
        name: ingredient.name, quantity: QuantityText.format(measure),
        unit: .measure(measure.unit), note: ingredient.note, isOptional: ingredient.isOptional)
    case .approximate(let approx, let unit)?:
      self.init(
        name: ingredient.name, unit: .approximate(approx, unit), note: ingredient.note,
        isOptional: ingredient.isOptional)
    case nil:
      self.init(
        name: ingredient.name, unit: .none, note: ingredient.note,
        isOptional: ingredient.isOptional)
    }
  }

  /// Takes the amount the recipe page shows for `ingredient`. Only ml and oz lines change unit:
  /// spoons, counts and "top up" stay as written, and so does a line already in `unit`.
  fileprivate mutating func show(
    _ ingredient: RecipeIngredient, as quantities: RecipeQuantities, in unit: VolumeUnit
  ) {
    if let mixer = quantities.mixer, mixer.ingredient == ingredient {
      showFlexible(mixer.guide, saving: mixer.guide.converted(to: .ml))
      return
    }
    guard let written = ingredient.amount?.measure?.unit, written == .ml || written == .oz,
      written != unit.measureUnit
    else { return }
    let shown = quantities[ingredient]
    // 5 and 10 ml read as teaspoons in ounces.
    let units: [MeasureUnit] = [.ml, .oz, .teaspoon]
    let text = shown.quantity
      .replacingOccurrences(of: amountLocale.groupingSeparator ?? ",", with: "")
      .replacingOccurrences(of: amountLocale.decimalSeparator ?? ".", with: ".")
    guard
      let shownUnit = units.first(where: {
        IngredientQuantity.unitName($0, plural: false) == shown.unit
      }), QuantityText.parse(text) != nil
    else { return }
    quantity = text
    self.unit = .measure(shownUnit)
  }

  fileprivate mutating func showFlexible(_ guide: Measure, saving saved: Measure?) {
    guard let saved else { return }
    quantity = QuantityText.format(guide)
    unit = .measure(guide.unit)
    flexible = Flexible(quantity: quantity, saved: saved)
  }

  var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

  /// `nil` when the name is blank. A quantity that doesn't parse leaves the amount out.
  func ingredient(isGarnish: Bool) -> RecipeIngredient? {
    guard !trimmedName.isEmpty else { return nil }
    let amount: Amount? =
      switch unit {
      case .measure(.oz) where flexible?.quantity == quantity:
        flexible.map { .measured($0.saved) }
      case .measure(let unit):
        QuantityText.parse(quantity).map { .measured(Measure($0.value, upTo: $0.upTo, unit)) }
      case .approximate(let approx, let unit): .approximate(approx, unit: unit)
      case .none: nil
      }
    return RecipeIngredient(
      name: trimmedName, amount: amount, isOptional: isOptional, isGarnish: isGarnish, note: note)
  }
}

/// Quantities as typed: "30", "22.5", "22,5", "1/2", "½", "1 1/2", "1½", "6-8", "6–8".
enum QuantityText {
  static func parse(_ text: String) -> (value: Double, upTo: Double?)? {
    let text = text.trimmingCharacters(in: .whitespaces)
    let parts = text.split(whereSeparator: { "-–—".contains($0) })
      .map { $0.trimmingCharacters(in: .whitespaces) }
    switch parts.count {
    case 1:
      return number(parts[0]).map { ($0, nil) }
    case 2:
      guard let low = number(parts[0]), let high = number(parts[1]), high > low else {
        return nil
      }
      return (low, high)
    default:
      return nil
    }
  }

  static func format(_ measure: Measure) -> String {
    func text(_ value: Double) -> String {
      // Ounces as a jigger marks them, when that's exactly the amount: "¾", not "0.75".
      if measure.unit == .oz {
        let marked = IngredientQuantity.fraction(value)
        if number(marked) == value { return marked }
      }
      // No thousands separator: it would read back as a decimal point.
      return RecipeFormatting.plainNumber(value).replacingOccurrences(of: ",", with: "")
    }
    let value = text(measure.value)
    return measure.upTo.map { "\(value)–\(text($0))" } ?? value
  }

  private static let vulgar: [Character: Double] = [
    "¼": 0.25, "½": 0.5, "¾": 0.75, "⅓": 1.0 / 3, "⅔": 2.0 / 3, "⅛": 0.125,
    "⅜": 0.375, "⅝": 0.625, "⅞": 0.875,
  ]

  private static func number(_ text: String) -> Double? {
    var text = text.replacingOccurrences(of: ",", with: ".")
    var total = 0.0
    if let last = text.last, let fraction = vulgar[last] {
      total += fraction
      text.removeLast()
      text = text.trimmingCharacters(in: .whitespaces)
      if text.isEmpty { return total }
    }
    let words = text.split(separator: " ")
    for word in words {
      if let slash = word.firstIndex(of: "/") {
        guard let n = Double(word[..<slash]), let d = Double(word[word.index(after: slash)...]),
          d > 0
        else { return nil }
        total += n / d
      } else {
        guard let value = Double(word) else { return nil }
        total += value
      }
    }
    return total > 0 ? total : nil
  }
}

extension BaseSpirit {
  /// The base spirits named in ingredient lines, most prominent (first listed) first, so a
  /// user recipe shows up under the Spirit filter.
  static func detect(in names: [String]) -> [BaseSpirit] {
    var found: [BaseSpirit] = []
    for name in names {
      let folded = BrowseItem.fold(name).lowercased()
      let words = folded.split(whereSeparator: { !$0.isLetter }).map(String.init)
      func matches(_ keyword: String) -> Bool {
        if keyword.contains(" ") { return folded.contains(keyword) }
        return words.contains { $0 == keyword || (keyword.count >= 5 && $0.hasPrefix(keyword)) }
      }
      guard let spirit = keywords.first(where: { $0.words.contains(where: matches) })?.spirit,
        !found.contains(spirit)
      else { continue }
      found.append(spirit)
    }
    return found
  }

  /// First match wins, so specific names come before general ones. Keywords match whole words
  /// (long ones also as a prefix: "whisk" → "whiskey"), so "ginger beer" isn't gin.
  private static let keywords: [(words: [String], spirit: BaseSpirit)] = [
    (["agricole"], .rhumAgricole),
    (["cachaca"], .cachaca),
    (["mezcal"], .mezcal),
    (["tequila"], .tequila),
    (["scotch", "islay"], .scotch),
    (["whisk", "bourbon", "rye"], .whiskey),
    (["pisco"], .pisco),
    (["grappa"], .grappa),
    (["aguardiente"], .aguardiente),
    (["cognac", "brandy", "calvados", "armagnac"], .brandy),
    (["rum", "rhum"], .rum),
    (["vodka"], .vodka),
    (["gin", "genever"], .gin),
    (
      ["campari", "aperol", "chartreuse", "fernet", "amaro", "cynar", "benedictine", "liqueur"],
      .bitterOrLiqueur
    ),
    (["prosecco", "champagne", "sparkling wine", "port", "sherry", "wine"], .wine),
  ]
}

extension RecipeDraft: Identifiable {
  var id: RecipeID { base.id }
}
