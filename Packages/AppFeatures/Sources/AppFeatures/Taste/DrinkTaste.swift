import CatalogKit
import Foundation
import RecipeKit

/// A recipe's taste on CatalogKit's six axes (journey 6).
///
/// The recipe's own `taste` is the source of truth: curated for every seed recipe, entered for user
/// recipes. Only a recipe without one (a shared or older user recipe) gets an estimate from its
/// ingredients (`estimate(of:)`), and the app never presents that estimate as fact.
enum DrinkTaste {
  static func taste(
    of recipe: Recipe, graph: IngredientGraph = .bundled, table: TasteTable = .bundled
  ) -> Taste? {
    if let curated = recipe.taste, !curated.isEmpty { return Taste(curated) }
    return estimate(of: recipe, graph: graph, table: table)
  }

  /// A guess from the ingredients: measured pours resolved to catalog keys the way the bar matcher
  /// does, blended by volume and watered down by technique. Garnishes are left out; amounts
  /// without a volume ("1 lime", "a splash") count as roughly what they pour. Also the suggestion
  /// the taste input starts from.
  static func estimate(
    of recipe: Recipe, graph: IngredientGraph = .bundled, table: TasteTable = .bundled
  ) -> Taste? {
    let pours = recipe.ingredients.compactMap { ingredient -> TasteTable.Pour? in
      guard !ingredient.isGarnish, let ml = millilitres(ingredient.amount) else { return nil }
      return .init(graph.requirement(for: ingredient.name).keys, millilitres: ml)
    }
    return table.taste(of: pours, technique: recipe.technique.rawValue)
  }

  /// Every recipe's taste by ID; recipes with nothing measurable are left out.
  static func tastes(
    of recipes: [Recipe], graph: IngredientGraph = .bundled, table: TasteTable = .bundled
  ) -> [RecipeID: Taste] {
    var tastes: [RecipeID: Taste] = [:]
    for recipe in recipes {
      tastes[recipe.id] = taste(of: recipe, graph: graph, table: table)
    }
    return tastes
  }

  /// About how much an amount pours. Rough on purpose: a lime gives about 25 ml of juice, a dash
  /// under a millilitre, a top-up a highball's worth.
  static func millilitres(_ amount: Amount?) -> Double? {
    switch amount {
    case .measured(let measure)?:
      if let ml = measure.millilitres { return ml }
      return measure.value * perCount(measure.unit)
    case .approximate(let approximation, let unit)?:
      let count: Double =
        switch approximation {
        case .few: 3
        case .splash: 10
        case .topUp: 60
        case .toTaste: 1
        }
      return approximation == .few ? count * perCount(unit ?? .dash) : count
    case nil:
      return nil
    }
  }

  private static func perCount(_ unit: MeasureUnit) -> Double {
    switch unit {
    case .dash: 0.8
    case .drop: 0.05
    case .pinch: 0.3
    case .piece: 25
    case .cube: 4
    case .leaf: 0.3
    case .sprig: 1
    case .slice: 5
    case .wedge: 7
    case .ml, .oz, .barSpoon, .teaspoon, .tablespoon: 0  // volumes: handled above
    }
  }
}

/// Everything Explore learns a palate from, gathered into `TasteProfile` signals by recipe ID.
enum TasteSignals {
  @MainActor
  static func gather(
    made: MadeDrinks?, favorites: Set<RecipeID>, canMake: [RecipeID]
  ) -> [String: [TasteProfile.Signal]] {
    var signals: [String: [TasteProfile.Signal]] = [:]
    for id in canMake { signals[id, default: []].append(.canMake) }
    for id in favorites { signals[id, default: []].append(.loved) }
    for (id, entry) in made?.entries ?? [:] {
      if entry.timesMade > 0 { signals[id, default: []].append(.made(count: entry.timesMade)) }
      switch entry.feedback {
      case .again?: signals[id, default: []].append(.again)
      case .fine?: signals[id, default: []].append(.fine)
      case .notForMe?: signals[id, default: []].append(.notForMe)
      case nil: break
      }
    }
    return signals
  }
}

extension Taste {
  /// A curated taste on the 0–1 scale: each level (0–3) is a third.
  init(_ taste: RecipeTaste) {
    self.init(
      Dictionary(
        uniqueKeysWithValues: TasteAxis.allCases.map { axis in
          (axis, Double(taste[RecipeTaste.Profile(axis)]) / Double(RecipeTaste.levels.upperBound))
        }))
  }
}

extension RecipeTaste {
  /// The nearest levels to an estimated taste: the taste input's starting suggestion.
  init(_ taste: Taste) {
    self.init(
      Dictionary(
        uniqueKeysWithValues: RecipeTaste.Profile.allCases.map { profile in
          (profile, Int((taste[TasteAxis(profile)] * Double(Self.levels.upperBound)).rounded()))
        }))
  }
}

extension RecipeTaste.Profile {
  init(_ axis: TasteAxis) { self = Self(rawValue: axis.rawValue)! }
}

extension TasteAxis {
  init(_ profile: RecipeTaste.Profile) { self = Self(rawValue: profile.rawValue)! }
}

extension TasteAxis {
  /// The axis as the app shows it ("Sweet", "Boozy"), localized. CatalogKit's `title` stays
  /// English: it's also the website's and the search vocabulary's.
  var displayName: String {
    switch self {
    case .sweet:
      String(localized: "Sweet", bundle: .recipeWords, comment: "Taste axis: how sweet a drink is")
    case .sour:
      String(localized: "Sour", bundle: .recipeWords, comment: "Taste axis: how sour a drink is")
    case .bitter:
      String(
        localized: "Bitter", bundle: .recipeWords, comment: "Taste axis: how bitter a drink is")
    case .boozy:
      String(
        localized: "Boozy", bundle: .recipeWords,
        comment: "Taste axis: how strong in alcohol a drink is")
    case .herbal:
      String(
        localized: "Herbal", bundle: .recipeWords, comment: "Taste axis: how herbal a drink is")
    case .fruity:
      String(
        localized: "Fruity", bundle: .recipeWords, comment: "Taste axis: how fruity a drink is")
    }
  }

  /// How a drink compares with another on this axis, as shown under a result ("lighter",
  /// "more bitter"), localized. Lowercase: it can follow another one after " · ".
  func displayComparison(_ direction: TasteDirection) -> String {
    switch (self, direction) {
    case (.boozy, .less):
      String(
        localized: "lighter", bundle: .recipeWords,
        comment: "Taste comparison with another drink: less alcohol")
    case (.boozy, .more):
      String(
        localized: "stronger", bundle: .recipeWords,
        comment: "Taste comparison with another drink: more alcohol")
    case (.sweet, .less):
      String(
        localized: "drier", bundle: .recipeWords,
        comment: "Taste comparison with another drink: less sweet")
    case (.sweet, .more):
      String(
        localized: "sweeter", bundle: .recipeWords, comment: "Taste comparison with another drink")
    case (.sour, .less):
      String(
        localized: "less sour", bundle: .recipeWords, comment: "Taste comparison with another drink"
      )
    case (.sour, .more):
      String(
        localized: "more sour", bundle: .recipeWords, comment: "Taste comparison with another drink"
      )
    case (.bitter, .less):
      String(
        localized: "less bitter", bundle: .recipeWords,
        comment: "Taste comparison with another drink")
    case (.bitter, .more):
      String(
        localized: "more bitter", bundle: .recipeWords,
        comment: "Taste comparison with another drink")
    case (.herbal, .less):
      String(
        localized: "less herbal", bundle: .recipeWords,
        comment: "Taste comparison with another drink")
    case (.herbal, .more):
      String(
        localized: "more herbal", bundle: .recipeWords,
        comment: "Taste comparison with another drink")
    case (.fruity, .less):
      String(
        localized: "less fruity", bundle: .recipeWords,
        comment: "Taste comparison with another drink")
    case (.fruity, .more):
      String(
        localized: "fruitier", bundle: .recipeWords, comment: "Taste comparison with another drink")
    }
  }
}
