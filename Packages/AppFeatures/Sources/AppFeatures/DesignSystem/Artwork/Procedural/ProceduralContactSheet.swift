import RecipeKit
import SwiftUI

#if DEBUG || AUTOMATION

/// Contact sheet for the procedural drinks: one recipe per glass, plus a few colors, foams and
/// garnishes. Route `procedural`.
struct ProceduralContactSheet: View {
  static let ids = [
    "iba.dry-martini", "iba.negroni", "iba.old-fashioned", "iba.mai-tai",
    "iba.cuba-libre", "iba.french-75", "iba.kir", "iba.missionarys-downfall",
    "iba.pisco-sour", "iba.pina-colada", "iba.iba-tiki", "iba.irish-coffee",
    "iba.mint-julep", "iba.moscow-mule", "iba.espresso-martini", "iba.bloody-mary",
    "iba.aviation", "iba.grasshopper", "iba.caipirinha", "iba.manhattan",
  ]

  /// No IBA recipe uses a clay cup, so one is borrowed.
  static var recipes: [Recipe] {
    var clay = Fixtures.recipe("iba.canchanchara")
    clay.glass = .clayCup
    return ids.map { Fixtures.recipe($0) } + [clay]
  }

  private let recipes = Self.recipes

  var body: some View {
    ScrollView {
      LazyVGrid(
        columns: [GridItem](repeating: GridItem(.flexible(), spacing: 2), count: 4), spacing: 2
      ) {
        ForEach(recipes, id: \.id) { recipe in
          ZStack(alignment: .bottomLeading) {
            ProceduralDrinkView(drink: ProceduralDrink(recipe: recipe))
              .aspectRatio(3 / 4, contentMode: .fit)
            VStack(alignment: .leading, spacing: 0) {
              Text(recipe.name).font(.system(size: 9, weight: .semibold))
              Text(recipe.glass.rawValue).font(.system(size: 8)).foregroundStyle(
                Theme.Colors.accent.color)
            }
            .foregroundStyle(Theme.Colors.textPrimary.color)
            .lineLimit(1)
            .padding(4)
          }
        }
      }
    }
    .background(Color.black)
  }
}

#endif
