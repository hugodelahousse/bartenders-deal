import RecipeKit
import SwiftUI

/// A painterly 3D drink, rendered as a still frame (deterministic, for routes and snapshots).
struct Drink3DStill: View {
  var drink: ProceduralDrink
  var take: PaintTake
  var angle: Float = 0
  @Environment(\.displayScale) private var scale

  var body: some View {
    GeometryReader { proxy in
      let size = CGSize(
        width: (proxy.size.width * scale).rounded(), height: (proxy.size.height * scale).rounded())
      if let image = Drink3DRenderer.shared?.image(
        drink: drink, take: take, size: size, scale: scale, angle: angle)
      {
        Image(decorative: image, scale: scale)
          .resizable()
          .accessibilityLabel("3D drink")
      } else {
        Color.black
      }
    }
    .background(Color.black)
  }
}

/// Step 1 of #46: one Negroni in both shading takes, side by side. Route `drink3d-takes`.
struct Drink3DTakes: View {
  var recipe: Recipe

  /// Only this take, full screen; nil shows both side by side.
  var only: PaintTake? = nil

  /// The spike shows the Negroni with an orange twist (the classic bar garnish) instead of the
  /// IBA spec's half slice, to try the peel.
  var drink: ProceduralDrink {
    var drink = ProceduralDrink(recipe: recipe)
    drink.garnishes = [.twist(RGBA(hex: 0xF28A1E))]
    return drink
  }

  var body: some View {
    VStack(spacing: 12) {
      Text(recipe.name)
        .font(.title2.weight(.semibold))
        .foregroundStyle(Theme.Colors.textPrimary.color)
      HStack(spacing: 2) {
        ForEach(only.map { [$0] } ?? PaintTake.allCases, id: \.self) { take in
          VStack(spacing: 6) {
            Drink3DStill(drink: drink, take: take, angle: 0.35)
              .aspectRatio(2 / 3, contentMode: .fit)
            Text(take.title)
              .font(.caption.weight(.semibold))
              .foregroundStyle(Theme.Colors.accent.color)
          }
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.black)
  }
}
