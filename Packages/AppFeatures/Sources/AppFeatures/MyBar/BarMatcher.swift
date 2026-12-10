import RecipeKit

/// One thing a recipe needs, satisfied by any of `keys` ("Bourbon or rye whiskey"). Equal when
/// the keys are.
struct BarRequirement: Hashable, Sendable {
  /// Never empty.
  let keys: [IngredientKey]
  /// For "Missing: …": the catalog name ("Soda water"), or the recipe's wording when several keys
  /// would do ("Bourbon or rye whiskey").
  let name: String
  /// The recipe's own wording, for garnish hints ("No orange slice").
  let line: String

  static func == (lhs: Self, rhs: Self) -> Bool { lhs.keys == rhs.keys }
  func hash(into hasher: inout Hasher) { hasher.combine(keys) }

  func isSatisfied(by bar: Set<IngredientKey>) -> Bool { keys.contains(where: bar.contains) }
}

/// How a recipe stands against a bar.
struct BarMatch: Identifiable, Sendable {
  let recipe: Recipe
  /// Required ingredients (not garnish, not optional) the bar lacks, in recipe order.
  let missing: [BarRequirement]
  /// Garnishes and optional ingredients the bar lacks: hints ("No orange slice"), never blockers.
  let missingExtras: [BarRequirement]

  var id: RecipeID { recipe.id }
  var canMake: Bool { missing.isEmpty }
}

/// Recipes grouped by how many required ingredients the bar lacks.
struct BarResults: Sendable {
  var canMake: [BarMatch] = []
  var missingOne: [BarMatch] = []
  var missingTwo: [BarMatch] = []
  var missingThreeOrMore: [BarMatch] = []

  /// Ingredients that would turn "missing one" drinks into "can make", most drinks first (ties by
  /// name): the shopping list.
  var unlocks: [(requirement: BarRequirement, count: Int)] {
    var counts: [BarRequirement: Int] = [:]
    for match in missingOne { counts[match.missing[0], default: 0] += 1 }
    return counts.map { ($0.key, $0.value) }
      .sorted {
        $0.count != $1.count ? $0.count > $1.count : $0.requirement.name < $1.requirement.name
      }
  }
}

/// Matches recipes against the ingredients in a bar. Pure: same recipes and bar, same answer.
///
/// - Can make: every required ingredient (not a garnish, not optional) is in the bar.
/// - Missing one / two / three or more: grouped by the number of missing required ingredients.
/// - Garnishes and optional ingredients never block; missing ones come back as hints.
/// - Lines that resolve to the same key count once (Mojito's lime juice and lime slice are limes).
struct BarMatcher: Sendable {
  let catalog: any IngredientCatalog

  init(catalog: any IngredientCatalog = StarterIngredientCatalog.shared) {
    self.catalog = catalog
  }

  func match(_ recipe: Recipe, bar: Set<IngredientKey>) -> BarMatch {
    var required: [BarRequirement] = []
    var extras: [BarRequirement] = []
    for ingredient in recipe.ingredients {
      let requirement = requirement(for: ingredient.name)
      if requirement.keys.allSatisfy(catalog.isStaple) { continue }
      if ingredient.isGarnish || ingredient.isOptional {
        if !extras.contains(requirement) { extras.append(requirement) }
      } else if !required.contains(requirement) {
        required.append(requirement)
      }
    }
    // A garnish that is also a required ingredient (lime juice + lime wedge) is reported once.
    extras.removeAll { extra in required.contains { !Set($0.keys).isDisjoint(with: extra.keys) } }
    return BarMatch(
      recipe: recipe,
      missing: required.filter { !$0.isSatisfied(by: bar) },
      missingExtras: extras.filter { !$0.isSatisfied(by: bar) })
  }

  /// Recipes in input order within each group.
  func results(for recipes: [Recipe], bar: Set<IngredientKey>) -> BarResults {
    var results = BarResults()
    for recipe in recipes {
      let match = match(recipe, bar: bar)
      switch match.missing.count {
      case 0: results.canMake.append(match)
      case 1: results.missingOne.append(match)
      case 2: results.missingTwo.append(match)
      default: results.missingThreeOrMore.append(match)
      }
    }
    return results
  }

  func requirement(for name: String) -> BarRequirement {
    let keys = catalog.keys(forIngredient: name)
    let display = keys.count == 1 ? catalog.displayName(of: keys[0]) : name
    return BarRequirement(keys: keys, name: display, line: name)
  }
}
