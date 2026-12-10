import RecipeKit
import SwiftUI

// Design mockups for #123 (user journeys), behind `mockup/*` routes only. Nothing here is wired
// into the app: no production screen reads these types. Coverage states stand in for #121's
// matching engine, and `MockTaste` is a rough sketch of the proposed taste model, good enough to
// make the mockups show plausible drinks. Delete this folder once the chosen designs are built.

// MARK: Coverage (#121 stand-in)

/// How the bar covers one ingredient line, as #121's engine will report it. Match quality is
/// words, never numbers. A substitute reads "⇆ Bourbon for rye whiskey": a small accent swap
/// glyph leading, then the words; VoiceOver says "Bourbon instead of rye whiskey".
enum MockCoverage: Hashable {
  case owned
  /// Made from something you own; `how` is the derivation's how-to ("Squeeze the limes").
  case derived(how: String)
  /// A stand-in, with the relationship's note; `inAPinch` for a last-resort fit.
  case substitute(with: String, note: String? = nil, inAPinch: Bool = false)
  case optionalMissing
  case missing

  var isBlocking: Bool { self == .missing }

  /// The small mark in front of an ingredient: quiet when fine, loud only when it matters.
  @ViewBuilder var mark: some View {
    switch self {
    case .owned, .derived, .substitute:
      Image(systemName: "checkmark").foregroundStyle(Color.textTertiary)
    case .optionalMissing:
      Image(systemName: "minus").foregroundStyle(Color.textTertiary)
    case .missing:
      Image(systemName: "circle.dashed").foregroundStyle(Color.flare)
    }
  }

  static let swapSymbol = "arrow.left.arrow.right"

  /// The swap icon as a glyph leading the words: tungsten, about the caption's x-height
  /// (caption2 beside 14 pt meta, so it scales with Dynamic Type), on its baseline. Never louder
  /// than the words after it.
  static var swapGlyph: Text {
    Text(Image(systemName: swapSymbol)).font(.caption2.weight(.semibold))
      .foregroundStyle(Color.accent)
  }

  /// "Bourbon for rye whiskey": the replaced ingredient in running text, lowercased.
  static func phrase(_ use: String, for replaces: String) -> String {
    "\(use) for \(replaces.lowercased())"
  }

  /// The caption under a recipe line: "⇆ Bourbon for rye whiskey · rounder, sweeter",
  /// "Squeeze the limes".
  func caption(line: String) -> Text? {
    switch self {
    case .owned: nil
    case .derived(let how): Text(how)
    case .substitute(let with, let note, let inAPinch):
      Text(
        "\(Self.swapGlyph) \([Self.phrase(with, for: line), inAPinch ? "in a pinch" : nil, note].compactMap { $0 }.joined(separator: " · "))"
      )
    case .optionalMissing: Text("Optional")
    case .missing: Text("Not in your bar")
    }
  }

  /// What VoiceOver reads for the caption.
  func spoken(line: String) -> String? {
    switch self {
    case .substitute(let with, let note, let inAPinch):
      ([(inAPinch ? "In a pinch, " : "") + "\(with) instead of \(line.lowercased())"]
        + [note].compactMap { $0 }).joined(separator: ", ")
    default: nil
    }
  }

  /// "⇆ Bourbon for rye whiskey, Aperol for Campari": a drink's stand-ins in a list row, one
  /// glyph leading.
  static func swapsText(_ swaps: [(use: String, replaces: String)]) -> Text {
    Text(
      "\(swapGlyph) \(swaps.map { phrase($0.use, for: $0.replaces) }.joined(separator: ", "))")
  }

  /// "Bourbon instead of rye whiskey": the same, for VoiceOver.
  static func spokenSwaps(_ swaps: [(use: String, replaces: String)]) -> String {
    swaps.map { "\($0.use) instead of \($0.replaces.lowercased())" }.joined(separator: ", ")
  }
}

extension Color {
  /// The one warning hue in the low-light palette (flare), for a missing ingredient only.
  static var flare: Color { Palette.flare.color }
}

/// A recipe as the redesigned lists see it: coverage, effort, strength and taste in one place.
struct MockDrink: Identifiable, Hashable {
  let recipe: Recipe
  var coverage: [MockCoverage]
  var id: RecipeID { recipe.id }

  var missing: [String] {
    zip(recipe.mixIngredients, coverage).filter { $0.1 == .missing }.map(\.0.name)
  }
  /// What you'd pour, and the line it replaces.
  var swaps: [(use: String, replaces: String)] {
    zip(recipe.mixIngredients, coverage).compactMap {
      if case .substitute(let with, _, _) = $0.1 { (with, $0.0.name) } else { nil }
    }
  }
  var taste: MockTaste { MockTaste(recipe) }

  static func == (a: Self, b: Self) -> Bool { a.id == b.id }
  func hash(into h: inout Hasher) { h.combine(id) }
}

@MainActor
enum MockBar {
  /// Hand-picked states for the mockups: what #121 would say for a home bar of ~15 bottles.
  static func drink(_ id: RecipeID, _ overrides: [Int: MockCoverage] = [:]) -> MockDrink {
    let recipe = Fixtures.recipe(id)
    let coverage = recipe.mixIngredients.indices.map { overrides[$0] ?? .owned }
    return MockDrink(recipe: recipe, coverage: coverage)
  }

  static var ready: [MockDrink] {
    [
      drink("iba.negroni"), drink("iba.daiquiri", [1: .derived(how: "Squeeze the limes")]),
      drink("common.gimlet", [1: .derived(how: "Squeeze the limes")]), drink("iba.dry-martini"),
      drink("iba.old-fashioned"),
      drink("iba.whiskey-sour", [1: .derived(how: "Squeeze the lemons")]),
    ]
  }

  static var withSwap: [MockDrink] {
    [
      drink("iba.manhattan", [0: .substitute(with: "Bourbon", note: "rounder, sweeter")]),
      drink("iba.sidecar", [0: .substitute(with: "Bourbon", inAPinch: true)]),
    ]
  }

  /// "One ingredient away", grouped by the bottle that unlocks them.
  static var oneAway: [(bottle: String, drinks: [MockDrink])] {
    [
      (
        "Soda water",
        [drink("iba.americano", [2: .missing]), drink("iba.john-collins", [3: .missing])]
      ),
      ("Tequila", [drink("iba.margarita", [0: .missing])]),
      ("Ginger beer", [drink("iba.moscow-mule", [1: .missing])]),
    ]
  }
}

// MARK: Effort and strength

enum MockEffort {
  /// Minutes from bottles out to glass in hand, judged from technique and line count.
  static func minutes(_ recipe: Recipe) -> Int {
    let base =
      switch recipe.technique {
      case .build: 1
      case .stir: 3
      case .shake, .muddle, .swizzle: 3
      case .blend: 5
      }
    return base + max(0, recipe.mixIngredients.count - 3)
  }

  static func meta(_ recipe: Recipe) -> String {
    "\(RecipeFormatting.participle(recipe.technique)) · \(minutes(recipe)) min"
  }
}

/// Three ticks, filled to the drink's strength: read at a glance, no words.
struct StrengthMeter: View {
  let strength: Strength
  var body: some View {
    let level = strength == .light ? 1 : strength == .medium ? 2 : 3
    HStack(spacing: 2) {
      ForEach(1...3, id: \.self) { i in
        Capsule()
          .fill(i <= level ? Color.textSecondary : Color.hairline)
          .frame(width: 3, height: 6 + CGFloat(i) * 3)
      }
    }
    .frame(height: 15, alignment: .bottom)
    .accessibilityLabel("\(strength.rawValue.capitalized) strength")
  }
}

// MARK: Taste (sketch of the proposed model)

/// A drink's taste on six axes, 0…1. Proposed source: derived from ingredients (each catalog item
/// carries a taste vector and ABV; a drink is the volume-weighted blend, diluted by technique),
/// with optional curated overrides per seed recipe. Here, a keyword table stands in for the
/// catalog data.
struct MockTaste: Hashable {
  enum Axis: String, CaseIterable, Hashable {
    case sweet, sour, bitter, boozy, herbal, fruity
    var title: String { rawValue.capitalized }
  }

  var values: [Axis: Double]

  subscript(_ axis: Axis) -> Double { values[axis] ?? 0 }

  init(values: [Axis: Double]) { self.values = values }

  init(_ recipe: Recipe) {
    var sum: [Axis: Double] = [:]
    var volume = 0.0
    var alcohol = 0.0
    for ingredient in recipe.mixIngredients {
      let ml = Self.millilitres(ingredient)
      let (taste, abv) = Self.profile(ingredient.name.lowercased())
      for (axis, v) in taste { sum[axis, default: 0] += v * ml }
      volume += ml
      alcohol += abv * ml
    }
    guard volume > 0 else {
      values = [:]
      return
    }
    let dilution =
      switch recipe.technique {
      case .build: 1.15
      case .stir: 1.25
      case .shake, .muddle, .swizzle: 1.35
      case .blend: 1.6
      }
    var values = sum.mapValues { min(1, $0 / volume * 1.6) }
    values[.boozy] = min(1, alcohol / (volume * dilution) / 0.26)
    self.values = values
  }

  /// Distance on every axis, `boozy` counted double: strength is what people notice first.
  func distance(to other: MockTaste) -> Double {
    Axis.allCases.reduce(0) { total, axis in
      let d = self[axis] - other[axis]
      return total + d * d * (axis == .boozy ? 2 : 1)
    }.squareRoot()
  }

  /// The two strongest axes, for a one-line description ("Bitter, boozy").
  var headline: String {
    Axis.allCases.sorted { self[$0] > self[$1] }.prefix(2).map(\.title)
      .joined(separator: " · ")
  }

  private static func millilitres(_ ingredient: RecipeIngredient) -> Double {
    switch ingredient.amount {
    case .measured(let m)?:
      switch m.unit {
      case .ml: return m.value
      case .oz: return m.value * 30
      case .dash: return m.value * 0.8
      case .teaspoon, .barSpoon: return m.value * 5
      case .tablespoon: return m.value * 15
      default: return 10
      }
    case .approximate(.topUp, _)?: return 70
    default: return 8
    }
  }

  private static func profile(_ name: String) -> ([Axis: Double], Double) {
    func has(_ words: String...) -> Bool { words.contains { name.contains($0) } }
    if has("campari") { return ([.bitter: 1.3, .sweet: 0.4], 0.25) }
    if has("aperol") { return ([.bitter: 0.5, .sweet: 0.6, .fruity: 0.3], 0.11) }
    if has("fernet", "amaro", "cynar") { return ([.bitter: 1, .herbal: 0.7], 0.3) }
    if has("chartreuse", "bénédictine", "benedictine") {
      return ([.herbal: 1, .sweet: 0.5], 0.45)
    }
    if has("vermouth", "lillet", "cocchi") {
      return (has("dry") ? [.herbal: 0.5] : [.sweet: 0.55, .herbal: 0.4], 0.16)
    }
    if has("lime", "lemon") && has("juice") { return ([.sour: 1], 0) }
    if has("grapefruit") { return ([.sour: 0.5, .bitter: 0.2, .fruity: 0.4], 0) }
    if has("syrup", "sugar", "honey", "grenadine", "orgeat", "falernum") {
      return ([.sweet: 1], 0)
    }
    if has("liqueur", "triple sec", "cointreau", "maraschino", "crème", "creme", "cassis") {
      return ([.sweet: 0.8, .fruity: 0.4], 0.3)
    }
    if has("bitters") { return ([.bitter: 0.4, .herbal: 0.4], 0.4) }
    if has("juice", "purée", "puree", "pineapple", "passion") {
      return ([.fruity: 0.9, .sweet: 0.4], 0)
    }
    if has("tonic") { return ([.bitter: 0.25, .sweet: 0.3], 0) }
    if has("ginger") { return ([.sweet: 0.35], 0) }
    if has("soda", "water", "prosecco", "champagne", "sparkling", "cola") {
      return (
        has("prosecco", "champagne", "sparkling") ? [.fruity: 0.2] : [:],
        has("prosecco", "champagne", "sparkling") ? 0.11 : 0
      )
    }
    if has("mint", "basil") { return ([.herbal: 0.8], 0) }
    if has("gin") { return ([.herbal: 0.45], 0.4) }
    if has("cream", "egg", "milk") { return ([:], 0) }
    if has("wine", "port", "sherry") { return ([.fruity: 0.3], 0.15) }
    // Base spirits: vodka, rum, whisky, brandy, tequila…
    return ([:], 0.4)
  }
}

@MainActor
extension MockTaste {
  /// The drinks nearest `recipe` in taste, optionally constrained ("lighter": less boozy).
  static func similar(
    to recipe: Recipe, in recipes: [Recipe], lighter: Bool = false, limit: Int = 4
  ) -> [Recipe] {
    let target = MockTaste(recipe)
    return recipes.filter { $0.id != recipe.id }
      .filter { !lighter || MockTaste($0)[.boozy] < target[.boozy] - 0.2 }
      .map { ($0, MockTaste($0).distance(to: target)) }
      .sorted { $0.1 < $1.1 }
      .prefix(limit).map(\.0)
  }
}

/// Six thin horizontal bars: a drink's taste, quiet enough to sit under a title.
struct TasteBars: View {
  let taste: MockTaste
  var compared: MockTaste?

  var body: some View {
    Grid(alignment: .leading, horizontalSpacing: Theme.Space.m, verticalSpacing: Theme.Space.s) {
      ForEach(MockTaste.Axis.allCases, id: \.self) { axis in
        GridRow {
          Text(axis.title)
            .textStyle(.meta)
            .foregroundStyle(.textSecondary)
          GeometryReader { geo in
            ZStack(alignment: .leading) {
              Capsule().fill(Color.hairline)
              Capsule().fill(Color.accent)
                .frame(width: max(4, geo.size.width * taste[axis]))
              if let compared {
                Rectangle().fill(Color.textPrimary)
                  .frame(width: 1.5, height: 10)
                  .offset(x: geo.size.width * compared[axis] - 0.75)
              }
            }
          }
          .frame(height: 4)
        }
      }
    }
  }
}

// MARK: Inline quantities in steps

/// A step with its tagged ingredients' quantities inline: "Pour in **30 ml gin**, …".
/// The quantity is set in the quantity face (tabular, tungsten), the ingredient in the step's
/// own weight, one notch up; untagged text is unchanged. Garnishes and unmeasured lines show the
/// label only. A quantity shows at an ingredient's first mention only.
enum InlineStep {
  /// - Parameter quantities: `false` for the long steps step mode lists as pours instead.
  static func text(
    _ recipe: Recipe, step: Int, servings: Int = 1, unit: VolumeUnit = .ml, size: CGFloat = 22,
    seen: Set<Int> = [], quantities: Bool = true
  ) -> Text {
    let base = Font.system(size: size)
    let quantityFont = TextStyle.quantity.font(size: size * 1.05)
    let unitFont = Font.system(size: size * 0.68, weight: .semibold)
    var result = Text("")
    var seen = seen
    for segment in recipe.stepSegments(recipe.steps[step]) {
      switch segment {
      case .text(let text):
        result = Text("\(result)\(Text(text).font(base))")
      case .ingredient(let index, let label):
        let ingredient = recipe.ingredients[index]
        let q = IngredientQuantity(ingredient, servings: servings, volumeUnit: unit)
        let name = Text(label).font(.system(size: size, weight: .semibold))
        if !quantities || q.quantity.isEmpty || ingredient.isGarnish || seen.contains(index) {
          result = Text("\(result)\(name)")
        } else {
          let amount = Text(q.quantity).font(quantityFont).foregroundStyle(Color.accent)
          // No-break spaces: "30 ml gin" never wraps apart.
          let unitText = Text(q.unit.map { "\u{202F}\($0)\u{00A0}" } ?? "\u{00A0}").font(unitFont)
            .foregroundStyle(Color.accent.opacity(0.8))
          result = Text("\(result)\(amount)\(unitText)\(name)")
        }
        seen.insert(index)
      }
    }
    return result
  }

  /// The measured ingredients a step pours, first mentions only.
  static func pours(_ recipe: Recipe, step: Int) -> [Int] {
    let seen = seen(before: step, in: recipe)
    var result: [Int] = []
    for case .ingredient(let i, _) in recipe.stepSegments(recipe.steps[step])
    where !seen.contains(i) && !result.contains(i) && !recipe.ingredients[i].isGarnish
      && recipe.ingredients[i].amount != nil
    {
      result.append(i)
    }
    return result
  }

  /// Ingredient indices mentioned before `step`, so later mentions skip the quantity.
  static func seen(before step: Int, in recipe: Recipe) -> Set<Int> {
    Set(
      recipe.steps.prefix(step).flatMap { recipe.stepSegments($0) }.compactMap {
        if case .ingredient(let i, _) = $0 { i } else { nil }
      })
  }
}

/// A method step with inline quantities, for the recipe detail.
struct InlineMethodRow: View {
  let recipe: Recipe
  let index: Int
  var servings = 1
  var unit: VolumeUnit = .ml

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.l) {
      Text("\(index + 1)")
        .textStyle(.stepNumber)
        .foregroundStyle(.accent)
        .frame(minWidth: 28, alignment: .leading)
      InlineStep.text(
        recipe, step: index, servings: servings, unit: unit, size: 21,
        seen: InlineStep.seen(before: index, in: recipe)
      )
      .foregroundStyle(Color.textPrimary)
      .lineSpacing(5)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.vertical, Theme.Space.l)
    .overlay(alignment: .bottom) {
      if index < recipe.steps.count - 1 {
        Rectangle().fill(Color.hairline).frame(height: 0.5)
      }
    }
  }
}

/// A caption over a mockup, so a screenshot says which option it shows.
struct MockLabel: View {
  let text: String
  var body: some View {
    Text(text)
      .font(.system(size: 11, weight: .bold, design: .monospaced))
      .foregroundStyle(Color.black)
      .padding(.horizontal, 6)
      .padding(.vertical, 2)
      .background(Capsule().fill(Color(red: 1, green: 0.91, blue: 0)))
  }
}

extension View {
  /// Tags a mockup screen in its top-trailing corner.
  func mockLabel(_ text: String) -> some View {
    overlay(alignment: .topTrailing) {
      MockLabel(text: text).padding(.trailing, 12).padding(.top, 2)
        .allowsHitTesting(false)
    }
  }
}
