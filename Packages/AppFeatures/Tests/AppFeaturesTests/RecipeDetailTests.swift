import Foundation
import RecipeKit
import SnapshotTesting
import SwiftUI
import Testing

@testable import AppFeatures

@MainActor
struct RecipeDetailTests {
  private func quantity(
    _ amount: Amount?, servings: Int = 1, unit: VolumeUnit = .ml, name: String = "X"
  ) -> IngredientQuantity {
    IngredientQuantity(
      RecipeIngredient(name: name, amount: amount), servings: servings, volumeUnit: unit)
  }

  @Test func millilitresScaleWithServings() {
    #expect(quantity(.ml(30)) == .init(quantity: "30", unit: "ml"))
    #expect(quantity(.ml(22.5), servings: 3) == .init(quantity: "67.5", unit: "ml"))
    #expect(quantity(.ml(45), servings: 4) == .init(quantity: "180", unit: "ml"))
  }

  @Test(arguments: [
    (7.5, "¼"), (15, "½"), (22.5, "¾"), (30, "1"), (45, "1½"), (50, "1¾"), (60, "2"),
    (20, "⅝"), (5, "⅛"), (1, "⅛"),
  ])
  func isolatedQuantitiesUseFractionGlyphs(ml: Double, expected: String) {
    #expect(quantity(.ml(ml), unit: .oz) == .init(quantity: expected, unit: "oz"))
  }

  @Test func ouncesScaleBeforeRounding() {
    // 3 × 22.5 ml = 67.5 ml = 2.25 oz.
    #expect(quantity(.ml(22.5), servings: 3, unit: .oz).quantity == "2¼")
  }

  @Test func nonVolumeUnitsAreNotConverted() {
    #expect(
      quantity(.measured(.init(1, .barSpoon)), unit: .oz) == .init(quantity: "1", unit: "bar spoon")
    )
    #expect(
      quantity(.measured(.init(1, .teaspoon)), servings: 2, unit: .oz, name: "Sugar")
        == .init(quantity: "2", unit: "tsp"))
    #expect(quantity(.measured(.init(2, .dash)), unit: .oz) == .init(quantity: "2", unit: "dashes"))
    #expect(quantity(.measured(.init(1, .dash)), unit: .oz) == .init(quantity: "1", unit: "dash"))
  }

  @Test func spoonsOfLiquidFollowTheUnitToggle() {
    let tbsp = Amount.measured(.init(1, .tablespoon))
    let tsp = Amount.measured(.init(1, .teaspoon))
    #expect(quantity(tbsp, name: "Grenadine") == .init(quantity: "15", unit: "ml"))
    #expect(quantity(tbsp, unit: .oz, name: "Grenadine") == .init(quantity: "½", unit: "oz"))
    #expect(quantity(tsp, name: "Grenadine") == .init(quantity: "5", unit: "ml"))
    #expect(quantity(tsp, unit: .oz, name: "Grenadine") == .init(quantity: "⅛", unit: "oz"))
    // Scaling happens before conversion: 4 × 1 tbsp = 60 ml = 2 oz.
    #expect(
      quantity(tbsp, servings: 4, unit: .oz, name: "Absinthe") == .init(quantity: "2", unit: "oz"))
  }

  /// Liquid spoons follow the chosen unit, with 5 and 10 ml shown in teaspoons in ounce mode.
  @Test(arguments: [
    ("iba.bees-knees", "Honey syrup", "10 ml", "2 tsp"),
    ("common.hot-toddy", "Raw honey", "10 ml", "2 tsp"),
    ("iba.caipirinha", "Sugar", "4 tsp", "4 tsp"),
    ("iba.irish-coffee", "Sugar", "1 tsp", "1 tsp"),
    ("iba.mint-julep", "Sugar", "1 tsp", "1 tsp"),
    ("iba.mint-julep", "Water", "10 ml", "2 tsp"),
    ("iba.mojito", "Sugar", "2 tsp", "2 tsp"),
    ("iba.monkey-gland", "Absinthe", "15 ml", "½ oz"),
    ("iba.monkey-gland", "Grenadine", "15 ml", "½ oz"),
    ("iba.sherry-cobbler", "Sugar", "1 tsp", "1 tsp"),
    ("iba.zombie", "Grenadine", "5 ml", "1 tsp"),
    ("common.sangria", "Sugar", "1 tsp", "1 tsp"),
    ("common.mulled-wine", "Sugar", "2 tsp", "2 tsp"),
    ("common.hot-buttered-rum", "Butter", "2 tsp", "2 tsp"),
  ])
  func seedSpoons(recipe: String, ingredient: String, ml: String, oz: String) throws {
    let drink = Fixtures.recipe(recipe)
    let item = try #require(drink.ingredients.first { $0.name == ingredient })
    #expect(RecipeQuantities(drink, volumeUnit: .ml)[item].text == ml)
    #expect(RecipeQuantities(drink, volumeUnit: .oz)[item].text == oz)
  }

  @Test func seedSpoonsAreAllCovered() {
    let spoons = Fixtures.library.recipes.flatMap { recipe in
      recipe.ingredients.compactMap { ingredient -> String? in
        guard case .measured(let m)? = ingredient.amount,
          m.unit == .teaspoon || m.unit == .tablespoon
        else { return nil }
        return "\(recipe.id)/\(ingredient.name)"
      }
    }
    #expect(spoons.count == 14, "New tsp/tbsp in the seed: add them to seedSpoons \(spoons)")
  }

  @Test func rangesScaleBothEnds() {
    #expect(
      quantity(.measured(.init(6, upTo: 8, .leaf)), servings: 2)
        == .init(quantity: "12–16", unit: "leaves"))
  }

  @Test func approximateAmountsNeverScale() {
    #expect(quantity(.approximate(.topUp), servings: 4) == .init(quantity: "Top up", unit: nil))
    #expect(
      quantity(.approximate(.few, unit: .dash), servings: 4)
        == .init(quantity: "A few", unit: "dashes"))
    #expect(quantity(.approximate(.splash)).quantity == "Splash")
    #expect(quantity(.approximate(.toTaste)).quantity == "To taste")
    #expect(quantity(nil) == .init(quantity: "", unit: nil))
  }

  @Test func eyebrowNamesTechniqueGlassAndIce() {
    #expect(RecipeDetailText.eyebrow(Fixtures.recipe("iba.negroni")) == "Built · Rocks · Cubed ice")
  }

  @Test func shareTextUsesTheQuantitiesOnScreen() {
    let text = RecipeDetailText.shareText(
      Fixtures.recipe("iba.fernandito"), servings: 2, volumeUnit: .oz)
    #expect(text.hasPrefix("Fernandito (×2)\n"))
    #expect(text.contains("• 3¼ oz Fernet-Branca"))
    #expect(text.contains("• Top up Cola"))
    #expect(text.contains("1. Pour the Fernet-Branca"))
    #expect(text.contains("2. Fill up with cola and stir gently."))
    #expect(!text.contains("{"))
  }

  @Test func methodStep() {
    let step = MethodStepRow(
      number: 2, text: "Shake hard with ice and fine strain into a chilled coupe."
    )
    .padding(.horizontal, Theme.Space.textInset)
    .frame(width: 402)
    .lowLightTheme()
    renderSnapshot(
      of: step,
      as: .image(
        precision: 0.99, perceptualPrecision: 0.98, layout: .sizeThatFits,
        traits: .init(userInterfaceStyle: .dark)))
  }
}
