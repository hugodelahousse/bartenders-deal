import RecipeKit
import SwiftData
import SwiftUI

/// Placeholder screens that exercise the tooling and show the seeded recipes. Feature issues
/// (and the design system, #5) replace them.
struct HomeView: View {
  let recipes: [Recipe]

  var body: some View {
    NavigationStack {
      List(recipes) { recipe in
        NavigationLink(value: recipe) {
          RecipeRow(recipe: recipe)
        }
      }
      .navigationTitle("Bartenders Deal")
      .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
    }
  }
}

/// Normal launch: the home screen over the live library.
struct LibraryHomeView: View {
  let library: RecipeLibrary

  var body: some View {
    HomeView(recipes: library.recipes)
      .modelContainer(library.container)
  }
}

struct RecipeRow: View {
  let recipe: Recipe

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: "wineglass")
        .font(.title3)
        .frame(width: 32)
        .foregroundStyle(.tint)
      VStack(alignment: .leading, spacing: 2) {
        Text(recipe.name).font(.headline)
        Text(RecipeFormatting.subtitle(recipe)).font(.subheadline).foregroundStyle(.secondary)
      }
    }
    .padding(.vertical, 4)
  }
}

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
