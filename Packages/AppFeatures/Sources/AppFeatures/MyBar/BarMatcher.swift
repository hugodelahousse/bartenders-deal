import CatalogKit
import RecipeKit

/// One thing a recipe needs, satisfied by any of `keys` ("Bourbon or rye whiskey"), with every
/// derivation, kind and substitute that could cover it. Equal when the keys are.
typealias BarRequirement = Requirement

/// How a recipe stands against a bar: CatalogKit's `RecipeMatch` with the recipe it's for.
struct BarMatch: Identifiable, Sendable {
  let recipe: Recipe
  let result: RecipeMatch

  var id: RecipeID { recipe.id }
  var tier: MatchTier { result.tier }
  /// Product of the required lines' scores: 1 when makeable as written, 0 when something's
  /// missing.
  var score: Double { result.score }
  /// Required ingredients (not garnish, not optional) the bar can't cover, in recipe order.
  var missing: [BarRequirement] { result.missing }
  /// Garnishes and optional ingredients the bar lacks: hints ("No orange slice"), never blockers.
  var missingExtras: [BarRequirement] { result.missingExtras }
  /// Required ingredients covered by a stand-in, worst first.
  var substitutes: [(requirement: BarRequirement, coverage: Coverage)] { result.substitutes }

  /// Makeable as written: every required ingredient owned, made from what you own, or swapped
  /// for an equivalent.
  var canMake: Bool { tier.isMakeable }
  /// Makeable, possibly with substitutes.
  var canMakeWithSubstitutes: Bool { tier.canMake }

  /// How the bar covers each line of the recipe, in recipe order.
  var lines: [LineMatch] { result.lines }
}

/// Recipes grouped by how the bar covers them.
struct BarResults: Sendable {
  var canMake: [BarMatch] = []
  /// Makeable with stand-ins, best score first.
  var withSubstitutes: [BarMatch] = []
  var missingOne: [BarMatch] = []
  var missingTwo: [BarMatch] = []
  var missingThreeOrMore: [BarMatch] = []

  /// Every group, best first.
  var all: [BarMatch] {
    canMake + withSubstitutes + missingOne + missingTwo + missingThreeOrMore
  }

  /// Ingredients that would turn "missing one" drinks into makeable ones, most drinks first (ties
  /// by name): the shopping list. Counted by what you'd buy (limes for lime juice).
  var unlocks: [(requirement: BarRequirement, count: Int)] {
    var counts: [IngredientKey: (BarRequirement, Int)] = [:]
    for match in missingOne {
      let requirement = match.missing[0]
      counts[requirement.purchaseKey, default: (requirement, 0)].1 += 1
    }
    return counts.values.map { ($0.0, $0.1) }
      .sorted {
        $0.count != $1.count ? $0.count > $1.count : $0.requirement.name < $1.requirement.name
      }
  }
}

/// Matches recipes against the ingredients in a bar, through CatalogKit's `IngredientGraph`.
/// Pure: same recipes and bar, same answer.
///
/// - Can make: every required ingredient (not a garnish, not optional) is owned, made from what
///   you own (limes → lime juice, sugar + water → simple syrup), or swapped for an equivalent.
/// - With substitutes: everything is covered, some of it by a close, workable or last-resort
///   stand-in (bourbon for rye, ~85%). Sorted by the recipe's score.
/// - Missing one / two / three or more: grouped by the number of uncovered required ingredients.
/// - Garnishes and optional ingredients never block or lower the score; missing ones are hints.
/// - Lines that resolve to the same key count once.
struct BarMatcher: Sendable {
  let graph: IngredientGraph
  let catalog: BundledIngredientCatalog
  var policy: MatchPolicy

  init(graph: IngredientGraph = .bundled, policy: MatchPolicy = .standard) {
    self.graph = graph
    catalog = BundledIngredientCatalog(graph: graph)
    self.policy = policy
  }

  func prepare(_ recipe: Recipe) -> PreparedRecipe {
    graph.prepare(id: recipe.id, lines: recipe.ingredients.map(IngredientLine.init))
  }

  /// The recipes resolved once, for matching against many bars.
  func index(_ recipes: [Recipe]) -> BarIndex { BarIndex(recipes: recipes, matcher: self) }

  func match(_ recipe: Recipe, bar: Set<IngredientKey>) -> BarMatch {
    BarMatch(
      recipe: recipe,
      result: graph.match(prepare(recipe), in: graph.availability(of: bar), policy: policy))
  }

  /// Recipes in input order within each group, except "with substitutes" (best score first).
  func results(for recipes: [Recipe], bar: Set<IngredientKey>) -> BarResults {
    index(recipes).results(for: bar)
  }

  func requirement(for name: String) -> BarRequirement { graph.requirement(for: name) }
}

extension IngredientLine {
  init(_ ingredient: RecipeIngredient) {
    self.init(ingredient.name, isOptional: ingredient.isOptional, isGarnish: ingredient.isGarnish)
  }
}

/// A library prepared for matching (CatalogKit's `RecipeIndex` plus the recipes): build it when
/// the recipes change, then match any bar in well under a millisecond.
struct BarIndex: Sendable {
  let recipes: [Recipe]
  let matcher: BarMatcher
  let index: RecipeIndex
  private let positions: [RecipeID: Int]

  init(recipes: [Recipe], matcher: BarMatcher = .init()) {
    self.recipes = recipes
    self.matcher = matcher
    index = RecipeIndex(graph: matcher.graph, recipes: recipes.map(matcher.prepare))
    positions = Dictionary(recipes.enumerated().map { ($1.id, $0) }) { first, _ in first }
  }

  func results(for bar: Set<IngredientKey>) -> BarResults {
    var results = BarResults()
    for (recipe, result) in zip(recipes, index.matches(for: bar, policy: matcher.policy)) {
      let match = BarMatch(recipe: recipe, result: result)
      switch result.tier {
      case .makeable: results.canMake.append(match)
      case .substitutes: results.withSubstitutes.append(match)
      case .missing(1): results.missingOne.append(match)
      case .missing(2): results.missingTwo.append(match)
      case .missing: results.missingThreeOrMore.append(match)
      }
    }
    // Stable: equal scores keep library order.
    results.withSubstitutes = results.withSubstitutes.enumerated()
      .sorted {
        $0.element.score != $1.element.score
          ? $0.element.score > $1.element.score : $0.offset < $1.offset
      }
      .map(\.element)
    return results
  }

  /// How many recipes `bar` makes as written (with `substitutes`, also those it makes with
  /// stand-ins).
  func makeableCount(for bar: Set<IngredientKey>, substitutes: Bool = false) -> Int {
    index.matches(for: bar, policy: matcher.policy).count {
      substitutes ? $0.tier.canMake : $0.tier.isMakeable
    }
  }

  /// One recipe of the library against `bar` (prepared already); `nil` if it isn't in it.
  func match(_ id: RecipeID, bar: Set<IngredientKey>) -> BarMatch? {
    guard let i = positions[id] else { return nil }
    let graph = matcher.graph
    return BarMatch(
      recipe: recipes[i],
      result: graph.match(index.recipes[i], in: graph.availability(of: bar), policy: matcher.policy)
    )
  }

  /// A recipe that gets better when something joins the bar.
  struct Improvement: Identifiable, Sendable {
    let before: BarMatch
    let after: BarMatch
    var id: RecipeID { after.id }
  }

  /// What adding `keys` to `bar` would unlock, best result first (newly makeable, then with
  /// substitutes, then fewer missing). Follows derivations and substitutes: adding limes unlocks
  /// lime-juice drinks, and lemon-juice drinks at a lower fit.
  func improvements(adding keys: Set<IngredientKey>, to bar: Set<IngredientKey>) -> [Improvement] {
    index.improvements(adding: keys, to: bar, policy: matcher.policy).compactMap { improvement in
      guard let i = positions[improvement.after.id] else { return nil }
      return Improvement(
        before: BarMatch(recipe: recipes[i], result: improvement.before),
        after: BarMatch(recipe: recipes[i], result: improvement.after))
    }
  }
}
