import RecipeKit
import SwiftUI

/// `drink25d-gallery`: a grid of varied drinks from the painted kit, one of every glass and most
/// ice and garnish kinds, all from recipe data. `drink25d-gallery/square`: the same drinks in 1:1
/// cells, the Browse card shape (the full-screen `drink25d/<id>` routes are the Detail hero).
struct PaintedDrinkGallery: View {
  var square = false

  static let ids = [
    "iba.negroni", "iba.dry-martini", "iba.daiquiri", "iba.french-75",
    "iba.mai-tai", "iba.pina-colada", "iba.moscow-mule", "iba.mint-julep",
    "iba.irish-coffee", "iba.spritz", "iba.pisco-sour", "iba.iba-tiki",
    "iba.espresso-martini", "iba.mojito", "iba.tequila-sunrise", "iba.three-dots-and-a-dash",
  ]

  var body: some View {
    let recipes = Self.ids.map { Fixtures.recipe($0) }
    VStack(spacing: 0) {
      Text("Painted drinks")
        .font(.headline)
        .foregroundStyle(Palette.tungsten.color)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
      Grid(horizontalSpacing: 0, verticalSpacing: 0) {
        ForEach(0..<4) { row in
          GridRow {
            ForEach(0..<4) { column in
              let recipe = recipes[row * 4 + column]
              VStack(spacing: 0) {
                if square {
                  PaintedDrinkView(recipe: recipe, framing: .card, immediate: true)
                    .aspectRatio(1, contentMode: .fit)
                } else {
                  PaintedDrinkView(recipe: recipe, framing: .card, immediate: true)
                }
                Text(recipe.name)
                  .font(.caption2)
                  .foregroundStyle(Palette.text.color.opacity(0.7))
                  .lineLimit(1)
                  .minimumScaleFactor(0.7)
                  .padding(.bottom, 6)
              }
            }
          }
        }
      }
    }
    .padding(.top, 8)
    .background(.black)
  }
}
