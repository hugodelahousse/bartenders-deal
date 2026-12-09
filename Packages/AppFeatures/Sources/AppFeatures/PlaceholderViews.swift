import RecipeKit
import SwiftUI

/// Placeholder detail screen; #7 replaces it.
struct RecipeDetailView: View {
  let recipe: Recipe

  var body: some View {
    List {
      Section {
        Text(recipe.summary)
      }
      Section("Ingredients") {
        ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { _, ingredient in
          Text(RecipeFormatting.line(ingredient))
        }
      }
      Section("Method") {
        ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
          Text("\(index + 1). \(step)")
        }
      }
    }
    .navigationTitle(recipe.name)
  }
}
