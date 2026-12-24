import RecipeKit
import Testing

@testable import AppFeatures

/// How French steps carry their quantities (#247): the label's article gives way to the measure.
@Suite("French step text") @MainActor
struct FrenchTextTests {
  func part(_ id: String, _ index: Int, _ label: String) -> StepText.Part {
    let recipe = Fixtures.recipe(id)
    let quantities = RecipeQuantities(recipe, servings: 1, volumeUnit: .ml)
    return StepText.frenchIngredient(
      index, of: recipe, label: label, quantity: quantities[recipe.ingredients[index]])
  }

  @Test func measuresTakeDe() {
    guard case .ingredient(let label, let pour?) = part("iba.negroni", 0, "le gin") else {
      Issue.record("no pour")
      return
    }
    #expect(label == "de\u{00A0}gin")
    #expect(pour.quantity == "30")
  }

  @Test func vowelsElide() {
    guard case .ingredient(let label, _) = part("iba.spritz", 1, "l'Aperol") else { return }
    #expect(label == "d'Aperol")
  }

  @Test func countsNameTheirNounFirst() {
    // Mojito: 6 sprigs of mint, labelled "la menthe".
    guard case .ingredient(let label, let pour?) = part("iba.mojito", 2, "la menthe") else {
      Issue.record("no pour")
      return
    }
    #expect(label == "de\u{00A0}menthe")
    #expect(pour.quantity == "6")
    #expect(pour.unit != nil)
  }

  @Test func countsThatNameTheThingStandAlone() {
    // Old Fashioned: 1 sugar cube, labelled "le morceau de sucre".
    guard
      case .ingredient(let label, let pour?) = part("iba.old-fashioned", 1, "le morceau de sucre")
    else {
      Issue.record("no pour")
      return
    }
    #expect(label == "morceau de sucre")
    #expect(pour.unit == nil)
  }

  @Test func garnishesKeepTheirArticle() {
    guard case .ingredient(let label, nil) = part("iba.negroni", 3, "une demi-rondelle") else {
      Issue.record("a garnish has no pour")
      return
    }
    #expect(label == "une demi-rondelle")
  }

  @Test func articles() {
    #expect(StepText.withoutArticle("les fraises") == "fraises")
    #expect(StepText.withoutArticle("l’eau") == "eau")
    #expect(StepText.withoutArticle("lime") == "lime")
    #expect(StepText.partitive("eau gazeuse") == "d'eau gazeuse")
    #expect(StepText.partitive("Église") == "d'Église")
  }
}
