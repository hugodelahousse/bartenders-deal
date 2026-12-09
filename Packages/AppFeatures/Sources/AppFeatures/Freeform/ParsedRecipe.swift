import CatalogKit
import Foundation
import RecipeKit

/// A recipe read from free text by `RecipeDraftParser`: every field filled in, with the ones the
/// parser guessed listed in `uncertain` so the editor can ask the user to check them. Nothing in
/// the text is dropped: what couldn't be placed is in `notes`.
public struct ParsedRecipe: Hashable, Sendable {
  /// A field the parser filled in without the text saying so outright.
  public enum Field: Hashable, Sendable {
    case name, technique, glass, ice, steps
    /// `ingredients[index]`
    case ingredient(Int)
    /// `garnishes[index]`
    case garnish(Int)
  }

  /// Empty when the text doesn't name the drink.
  public var name: String
  public var ingredients: [ParsedIngredient]
  public var garnishes: [ParsedIngredient]
  /// Plain text; `recipe(id:)` adds `{index:label}` ingredient tags.
  public var steps: [String]
  public var technique: Technique
  public var glass: Glass
  public var ice: Ice
  public var uncertain: Set<Field>
  /// Parts of the text that didn't fit any field, in order.
  public var notes: [String]
  /// What was parsed, verbatim.
  public var sourceText: String

  public init(
    name: String, ingredients: [ParsedIngredient], garnishes: [ParsedIngredient] = [],
    steps: [String] = [], technique: Technique, glass: Glass, ice: Ice,
    uncertain: Set<Field> = [], notes: [String] = [], sourceText: String = ""
  ) {
    self.name = name
    self.ingredients = ingredients
    self.garnishes = garnishes
    self.steps = steps
    self.technique = technique
    self.glass = glass
    self.ice = ice
    self.uncertain = uncertain
    self.notes = notes
    self.sourceText = sourceText
  }

  /// A user recipe ready to save: ingredients then garnishes, steps tagged with the ingredients
  /// they mention, base spirits detected from the ingredient names.
  public func recipe(id: RecipeID = UserRecipes.newID()) -> Recipe {
    var recipe = Recipe.newUserRecipe(id: id)
    recipe.name = name
    recipe.technique = technique
    recipe.glass = glass
    recipe.ice = ice
    recipe.ingredients =
      ingredients.map { $0.recipeIngredient(isGarnish: false) }
      + garnishes.map { $0.recipeIngredient(isGarnish: true) }
    recipe.steps = StepTagger.tag(steps, ingredients: recipe.ingredients)
    recipe.tags.baseSpirits = BaseSpirit.detect(in: ingredients.map(\.name))
    return recipe
  }
}

/// One ingredient line of a `ParsedRecipe`.
public struct ParsedIngredient: Hashable, Sendable {
  /// The catalog's name when the line matched one ("Rye whiskey"), else the words as written.
  public var name: String
  public var amount: Amount?
  /// The catalog item the name matched, `nil` for an ingredient we don't know.
  public var catalogItemID: CatalogItemID?
  public var isOptional: Bool
  public var note: String?

  public init(
    name: String, amount: Amount? = nil, catalogItemID: CatalogItemID? = nil,
    isOptional: Bool = false, note: String? = nil
  ) {
    self.name = name
    self.amount = amount
    self.catalogItemID = catalogItemID
    self.isOptional = isOptional
    self.note = note
  }

  func recipeIngredient(isGarnish: Bool) -> RecipeIngredient {
    RecipeIngredient(
      name: name, amount: amount, isOptional: isOptional, isGarnish: isGarnish, note: note)
  }
}

/// Wraps the first mention of each ingredient in a step as an `{index:label}` tag (#38), so the
/// detail and Make It screens can link it: "Stir the rye and vermouth" →
/// "Stir the {0:rye} and {1:vermouth}". Looks for the full name first, then its telling words.
enum StepTagger {
  static func tag(_ steps: [String], ingredients: [RecipeIngredient]) -> [String] {
    var tagged = Set<Int>()
    return steps.map { step in
      var step = step
      for (index, ingredient) in ingredients.enumerated() where !tagged.contains(index) {
        for term in terms(for: ingredient.name) {
          guard let range = find(term, in: step) else { continue }
          let label = step[range]
          step.replaceSubrange(range, with: "{\(index):\(label)}")
          tagged.insert(index)
          break
        }
      }
      return step
    }
  }

  /// "Fresh lime juice" → ["fresh lime juice", "lime juice", "lime"].
  private static func terms(for name: String) -> [String] {
    let words = name.lowercased().split(separator: " ").map(String.init)
    let telling = words.filter { $0.count >= 3 && !generic.contains($0) }
    var terms = [words.joined(separator: " ")]
    if telling.count > 1 { terms.append(telling.joined(separator: " ")) }
    terms += telling
    return terms.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
  }

  private static let generic: Set<String> = [
    "fresh", "juice", "syrup", "whiskey", "whisky", "liqueur", "bitters", "the", "and", "with",
    "water", "red", "white", "dry", "sweet", "aged", "london",
  ]

  /// A whole-word, case-insensitive match outside existing tags.
  private static func find(_ term: String, in step: String) -> Range<String.Index>? {
    var searchStart = step.startIndex
    while let range = step.range(
      of: term, options: [.caseInsensitive, .diacriticInsensitive],
      range: searchStart..<step.endIndex)
    {
      let before =
        range.lowerBound > step.startIndex ? step[step.index(before: range.lowerBound)] : " "
      let after = range.upperBound < step.endIndex ? step[range.upperBound] : " "
      let open = step[..<range.lowerBound].filter { $0 == "{" }.count
      let close = step[..<range.lowerBound].filter { $0 == "}" }.count
      if !before.isLetter, !after.isLetter || after == "s", open == close {
        return range
      }
      searchStart = range.upperBound
    }
    return nil
  }
}
