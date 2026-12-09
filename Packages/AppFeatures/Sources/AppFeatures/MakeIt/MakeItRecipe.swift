import AppIntents
import Foundation
import MakeItKit
import RecipeKit

/// Registers MakeItKit's intents through AppFeatures (the app includes this package).
public struct AppFeaturesIntents: AppIntentsPackage {
  public static var includedPackages: [any AppIntentsPackage.Type] { [MakeItKitIntents.self] }
}

/// Step text for places that can't render markup (Live Activity, make-it mode).
///
/// #38 adds inline ingredient markup to seed steps (`Stir {0:gin} and {1:Campari}`). Everything
/// here goes through `plain(_:)` so braces never show, whichever seed is bundled.
/// Once `Recipe.plainTextSteps` (#38) is on main this can delegate to it.
enum RecipeStepText {
  /// `{index:label}` tags become `label`; stray braces are dropped.
  static func plain(_ step: String) -> String {
    let tag = /\{\s*\d+\s*:([^{}]*)\}/
    return step.replacing(tag) { String($0.output.1) }
      .replacing(/[{}]/, with: "")
  }

  static func plainSteps(_ recipe: Recipe) -> [String] {
    recipe.steps.map(plain)
  }
}

/// Which ingredients a step uses, so make-it mode can show their quantities next to it.
///
/// Steps tagged with #38's markup (`{0:gin}`) say so exactly. Untagged steps are matched by name:
/// "Add the Campari and vermouth" finds Campari and Sweet vermouth (any run of words from the
/// name, longest first, skipping words another ingredient shares), and "Add everything…" means
/// every mix ingredient. Garnishes and ingredients without an amount are left out.
enum StepIngredients {
  static func indices(in step: String, of recipe: Recipe) -> [Int] {
    let measured = recipe.ingredients.indices.filter {
      !recipe.ingredients[$0].isGarnish && recipe.ingredients[$0].amount != nil
    }
    let tagged = Set(
      step.matches(of: /\{\s*(\d+)\s*:/).compactMap { Int($0.output.1) })
    if !tagged.isEmpty { return measured.filter(tagged.contains) }

    let text = normalized(RecipeStepText.plain(step))
    if text.contains(" everything ") || text.contains(" all ingredients ")
      || text.contains(" all the ingredients ")
    {
      return measured
    }
    let names = measured.map { phrases(recipe.ingredients[$0].name) }
    return measured.indices.filter { i in
      // Phrases no other measured ingredient shares ("juice" in lime and lemon juice is ambiguous).
      let others = names.indices.filter { $0 != i }.flatMap { names[$0] }
      return names[i].contains { !others.contains($0) && text.contains(" \($0) ") }
    }.map { measured[$0] }
  }

  /// "30 ml Gin · 30 ml Campari" for each step, at `servings` and in `volumeUnit`.
  static func quantities(_ recipe: Recipe, servings: Int, volumeUnit: VolumeUnit) -> [String] {
    recipe.steps.map { step in
      indices(in: step, of: recipe).map {
        line(recipe.ingredients[$0], servings: servings, volumeUnit: volumeUnit)
      }.joined(separator: " · ")
    }
  }

  static func line(_ ingredient: RecipeIngredient, servings: Int, volumeUnit: VolumeUnit)
    -> String
  {
    let q = IngredientQuantity(ingredient, servings: servings, volumeUnit: volumeUnit)
    return ([q.quantity, q.unit ?? ""].filter { !$0.isEmpty } + [ingredient.name])
      .joined(separator: " ")
  }

  private static let fillers: Set<String> = [
    "fresh", "white", "dry", "sweet", "red", "dark", "light", "old", "aged", "the", "and", "of",
    "de", "or", "with", "a",
  ]

  /// Runs of words from `name`, longest first, minus lone filler words.
  private static func phrases(_ name: String) -> [String] {
    let words = normalized(name).split(separator: " ").map(String.init)
    var result: [String] = []
    for length in stride(from: words.count, through: 1, by: -1) {
      for start in 0...(words.count - length) {
        let run = words[start..<(start + length)]
        if length == 1, fillers.contains(run[start]) || run[start].count < 3 { continue }
        result.append(run.joined(separator: " "))
      }
    }
    return result
  }

  /// Lowercased, accents folded, punctuation as spaces, padded so `" word "` finds whole words.
  private static func normalized(_ text: String) -> String {
    let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    let words = folded.split { !$0.isLetter && !$0.isNumber }
    return " " + words.joined(separator: " ") + " "
  }
}

extension MakeItActivityAttributes {
  /// The Live Activity for making `recipe`: plain-text steps, each step's quantities at the
  /// chosen servings and unit, and a glyph of its glass and color.
  init(recipe: Recipe, servings: Int = 1, volumeUnit: VolumeUnit = .ml) {
    self.init(
      recipeID: recipe.id, name: recipe.name, steps: RecipeStepText.plainSteps(recipe),
      quantities: StepIngredients.quantities(recipe, servings: servings, volumeUnit: volumeUnit),
      glyph: DrinkGlyph(recipe: recipe))
  }
}

extension DrinkGlyph {
  /// The procedural art's glass family and blended drink color (#31), small enough to ship in
  /// the activity's attributes.
  init(recipe: Recipe) {
    let drink = ProceduralDrink(recipe: recipe)
    // Opaque vessels hide the drink; show their body color instead.
    let color = GlassProfile.of(recipe.glass).body ?? drink.liquid.over(Palette.ink)
    self.init(vessel: Vessel(recipe.glass), color: color.hex)
  }
}

extension DrinkGlyph.Vessel {
  init(_ glass: Glass) {
    self =
      switch glass {
      case .cocktail: .coupe
      case .wine, .goblet, .copo, .hurricane: .bowl
      case .flute: .flute
      case .rocks, .doubleRocks: .tumbler
      case .highball: .tall
      case .tiki, .julepCup, .copperMug, .clayCup, .irishCoffee: .mug
      }
  }
}

extension RGBA {
  /// 0xRRGGBB, alpha dropped.
  var hex: UInt32 {
    func byte(_ c: Double) -> UInt32 { UInt32((min(max(c, 0), 1) * 255).rounded()) }
    return byte(red) << 16 | byte(green) << 8 | byte(blue)
  }
}
