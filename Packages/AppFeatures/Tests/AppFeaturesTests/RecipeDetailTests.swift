import Foundation
import RecipeKit
import SnapshotTesting
import SwiftUI
import Testing

@testable import AppFeatures

@MainActor
struct RecipeDetailTests {
  private func quantity(
    _ amount: Amount?, servings: Int = 1, unit: VolumeUnit = .ml
  ) -> IngredientQuantity {
    IngredientQuantity(
      RecipeIngredient(name: "X", amount: amount), servings: servings, volumeUnit: unit)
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
  func ouncesReadLikeAJigger(ml: Double, expected: String) {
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
      quantity(.measured(.init(1, .teaspoon)), servings: 2, unit: .oz)
        == .init(quantity: "2", unit: "tsp"))
    #expect(quantity(.measured(.init(2, .dash)), unit: .oz) == .init(quantity: "2", unit: "dashes"))
    #expect(quantity(.measured(.init(1, .dash)), unit: .oz) == .init(quantity: "1", unit: "dash"))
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
    assertSnapshot(
      of: step,
      as: .image(
        precision: 0.99, perceptualPrecision: 0.98, layout: .sizeThatFits,
        traits: .init(userInterfaceStyle: .dark)))
  }
}
