import MakeItKit
import RecipeKit
import Testing

@testable import AppFeatures

@MainActor
struct RecipeQuantitiesTests {
  @Test func brambleScalesBeforeChoosingJiggerMarks() {
    let recipe = Fixtures.recipe("iba.bramble")
    func amounts(_ servings: Int, _ unit: VolumeUnit) -> [String] {
      let quantities = RecipeQuantities(recipe, servings: servings, volumeUnit: unit)
      return recipe.mixIngredients.map { quantities[$0].text }
    }
    #expect(amounts(1, .oz) == ["1½ oz", "¾ oz", "½ oz", "½ oz"])
    #expect(amounts(2, .oz) == ["3½ oz", "1¾ oz", "¾ oz", "1 oz"])
    #expect(amounts(3, .oz) == ["5 oz", "2½ oz", "1¼ oz", "1½ oz"])
    #expect(amounts(1, .ml) == ["50 ml", "25 ml", "12.5 ml", "15 ml"])
  }

  @Test func samePoursInInstructionsSiriAndShares() {
    let recipe = Fixtures.recipe("iba.bramble")
    let steps = StepText.parts(recipe, servings: 1, volumeUnit: .oz).map(StepText.plain)
    #expect(steps[0] == "Shake the 1½ oz gin, ¾ oz lemon and ½ oz syrup with ice.")
    #expect(steps[2].contains("½ oz crème de mûre"))
    #expect(MakeItActivityAttributes(recipe: recipe, volumeUnit: .oz).steps.map(\.plain) == steps)
    let shared = ShareContent.recipe(recipe, volumeUnit: .oz)
    let expected = [
      "1½ oz Gin", "¾ oz Fresh lemon juice", "½ oz Sugar syrup", "½ oz Crème de mûre",
    ]
    #expect(shared.preview.sections[0].lines == expected)
    #expect(shared.cacheKey != ShareContent.recipe(recipe, volumeUnit: .ml).cacheKey)
    for line in expected {
      #expect(shared.plainText.contains(line))
      #expect(SiriAnswers.howTo(recipe, volumeUnit: .oz).contains(line))
    }
    #expect(shared.payload.recipes[0].ingredients == recipe.ingredients)
  }

  @Test func onlyFixedRequiredPoursAffectBalance() {
    var recipe = Fixtures.recipe("iba.bramble")
    let extras: [RecipeIngredient] = [
      .init(name: "Sparkling wine", amount: .ml(50), isOptional: true),
      .init(name: "Rinse", amount: .ml(2), isGarnish: true),
      .init(name: "Water", amount: .measured(.init(15, upTo: 30, .ml))),
      .init(name: "Sugar", amount: .measured(.init(2, .teaspoon))),
      .init(name: "Bitters", amount: .measured(.init(2, .dash))),
      .init(name: "Soda", amount: .approximate(.topUp)),
    ]
    recipe.ingredients += extras
    let quantities = RecipeQuantities(recipe, volumeUnit: .oz)
    #expect(quantities[recipe.ingredients[0]].text == "1½ oz")
    #expect(
      extras.map { quantities[$0].text } == [
        "1¾ oz", "⅛ oz", "½–1 oz", "2 tsp", "2 dashes", "Top up",
      ])
  }

  @Test func equalPartsStayEqualEvenWhenQuarterOuncesCannotFit() {
    let recipe = Fixtures.recipe("iba.grasshopper")
    let one = RecipeQuantities(recipe, volumeUnit: .oz)
    let two = RecipeQuantities(recipe, servings: 2, volumeUnit: .oz)
    for item in recipe.mixIngredients {
      #expect(one[item].text == "20 ml")
      #expect(two[item].text == "1¼ oz")
    }
  }

  /// Check what actually prints, including tiny pours and the fallback, at every stepper size.
  @Test func catalogPoursStayWithinBudget() throws {
    var outsideFivePercent: [String] = []
    for recipe in Fixtures.library.recipes {
      for servings in 1...12 {
        let quantities = RecipeQuantities(recipe, servings: servings, volumeUnit: .oz)
        var total = 0.0
        var shown = 0.0
        for ingredient in recipe.mixIngredients where !ingredient.isOptional {
          guard let measure = ingredient.amount?.measure, measure.upTo == nil,
            measure.followsVolumeUnit(for: ingredient.name), let ml = measure.millilitres
          else { continue }
          let q = quantities[ingredient]
          let value = try #require(QuantityText.parse(q.quantity)?.value)
          let original = ml * Double(servings)
          let actual: Double
          switch q.unit {
          case "oz":
            #expect((value * 4).rounded() == value * 4)
            actual = value * MeasureUnit.millilitresPerOunce
          case "tsp":
            #expect(value == 1 || value == 2)
            actual = value * 5
          default:
            #expect(q.unit == "ml" && recipe.id == "iba.grasshopper" && servings == 1)
            actual = value
          }
          #expect(abs(actual - original) <= original * 0.2, "\(recipe.id) · \(ingredient.name)")
          total += original
          shown += actual
        }
        let difference = abs(shown - total)
        #expect(difference <= min(total * 0.1, 10 * Double(servings)), "\(recipe.id) ×\(servings)")
        if servings == 1 && difference > total * 0.05 { outsideFivePercent.append(recipe.name) }
      }
    }
    #expect(
      outsideFivePercent.sorted() == [
        "Blood and Sand", "French Connection", "Porn Star Martini", "Russian Spring Punch",
      ])
  }
}
