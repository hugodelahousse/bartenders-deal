import AppIntents
import Foundation
import MakeItKit
import RecipeKit

/// Registers MakeItKit's intents through AppFeatures (the app includes this package).
public struct AppFeaturesIntents: AppIntentsPackage {
  public static var includedPackages: [any AppIntentsPackage.Type] { [MakeItKitIntents.self] }
}

/// Which ingredients a step uses, so make-it mode can show their quantities next to it.
///
/// Steps tagged with #38's markup (`{0:gin}`, parsed by `Recipe.stepSegments`) say so exactly. Untagged steps are matched by name:
/// "Add the Campari and vermouth" finds Campari and Sweet vermouth (any run of words from the
/// name, longest first, skipping words another ingredient shares), and "Add everything…" means
/// every mix ingredient. Garnishes and ingredients without an amount are left out.
enum StepIngredients {
  static func indices(in step: String, of recipe: Recipe) -> [Int] {
    let measured = recipe.ingredients.indices.filter {
      !recipe.ingredients[$0].isGarnish && recipe.ingredients[$0].amount != nil
    }
    let segments = recipe.stepSegments(step)
    let tagged = Set(
      segments.compactMap { if case .ingredient(let index, _) = $0 { index } else { nil } })
    if !tagged.isEmpty { return measured.filter(tagged.contains) }

    let text = normalized(segments.plainText)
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
  /// The Live Activity for making `recipe`: its steps with their quantities inline at the chosen
  /// servings and unit, as in the app, and a glyph of its glass and color.
  init(recipe: Recipe, servings: Int = 1, volumeUnit: VolumeUnit = .ml) {
    let parts = StepText.parts(recipe, servings: servings, volumeUnit: volumeUnit)
    self.init(
      recipeID: recipe.id, name: recipe.name,
      steps: zip(recipe.steps, parts).map { step, parts in
        MakeItActivityStep(
          recipe: recipe, step: step, parts: parts, servings: servings, volumeUnit: volumeUnit)
      },
      glyph: DrinkGlyph(recipe: recipe))
  }
}

extension MakeItActivityStep {
  /// A step as the Lock Screen shows it.
  /// - Tagged ingredients carry their quantity inline, as in the app; past three pours the
  ///   sentence goes without them, as the app lists them instead (Zombie, step 1).
  /// - An untagged step that names measured ingredients (an older user recipe) gets them on a
  ///   line of their own: "30 ml Campari · 30 ml Sweet vermouth".
  init(
    recipe: Recipe, step: String, parts: [StepText.Part], servings: Int, volumeUnit: VolumeUnit
  ) {
    let pours = parts.compactMap { if case .ingredient(_, let pour?) = $0 { pour } else { nil } }
    let isTagged = parts.contains { if case .ingredient = $0 { true } else { false } }
    let inline = pours.count <= 3
    var runs: [Run] = parts.map {
      switch $0 {
      case .text(let text): Run(text)
      case .ingredient(let label, let pour):
        inline
          ? Run(
            label, isIngredient: true, quantity: pour?.quantity, unit: pour?.unit,
            noun: pour?.noun)
          : Run(label, isIngredient: true)
      }
    }
    var amounts = pours.map { (quantity: $0.quantity, unit: $0.unit ?? $0.noun) }
    if !isTagged {
      let named = StepIngredients.indices(in: step, of: recipe)
      for (n, index) in named.enumerated() {
        let ingredient = recipe.ingredients[index]
        let q = IngredientQuantity(ingredient, servings: servings, volumeUnit: volumeUnit)
        runs.append(Run(n == 0 ? "\n" : " · "))
        runs.append(Run(ingredient.name, isIngredient: true, quantity: q.quantity, unit: q.unit))
        amounts.append((q.quantity, q.unit))
      }
    }
    self.init(runs, pour: Self.pour(amounts))
  }

  /// One amount, or several equal ones ("30 ml ×3"); `nil` for none or a mix.
  static func pour(_ amounts: [(quantity: String, unit: String?)]) -> Pour? {
    guard let first = amounts.first,
      amounts.allSatisfy({ $0.quantity == first.quantity && $0.unit == first.unit })
    else { return nil }
    return Pour(quantity: first.quantity, unit: first.unit, times: amounts.count)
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

extension [RecipeStepSegment] {
  fileprivate var plainText: String {
    map {
      switch $0 {
      case .text(let text), .ingredient(_, let text): text
      }
    }.joined()
  }
}
