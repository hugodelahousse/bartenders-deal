import RecipeKit

struct BookPageText {
  struct Run: Equatable {
    let text: String
    let glows: Bool
  }

  let steps: [[Run]]
  let ingredients: [String]

  init(_ recipe: Recipe) {
    steps = recipe.shownSteps().map { step in
      recipe.stepSegments(step).map { segment in
        switch segment {
        case .text(let text): Run(text: text, glows: false)
        case .ingredient(_, let text): Run(text: text, glows: true)
        }
      }
    }
    ingredients = recipe.ingredients.map { ingredient in
      let amount = IngredientQuantity(ingredient, servings: 1, volumeUnit: .ml)
      return [amount.quantity, amount.unit, ingredient.shownName()].compactMap { $0 }
        .filter { !$0.isEmpty }
        .joined(separator: " ")
    }
  }
}
