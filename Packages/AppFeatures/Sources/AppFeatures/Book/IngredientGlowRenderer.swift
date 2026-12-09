import SwiftUI

struct IngredientGlow: TextAttribute {}

struct IngredientGlowRenderer: TextRenderer {
  var shimmer: Double?
  var displayPadding: EdgeInsets { EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8) }

  func draw(layout: Text.Layout, in context: inout GraphicsContext) {
    let runs = layout.flatMap { $0 }
    let ingredients = runs.filter { $0[IngredientGlow.self] != nil }
    let accent = Theme.Colors.accent.color

    if !ingredients.isEmpty {
      var glow = context
      glow.addFilter(.shadow(color: accent.opacity(0.68), radius: 3, options: .shadowOnly))
      for run in ingredients { glow.draw(run) }

      if let shimmer {
        let bounds = layout.reduce(CGRect.null) { $0.union($1.typographicBounds.rect) }
          .insetBy(dx: -8, dy: -8)
        let width: CGFloat = 32
        let center = bounds.minX - width + (bounds.width + 2 * width) * shimmer
        context.drawLayer { sweep in
          sweep.clipToLayer { mask in
            mask.fill(
              Path(bounds),
              with: .linearGradient(
                Gradient(colors: [.clear, .white, .clear]),
                startPoint: CGPoint(x: center - width, y: 0),
                endPoint: CGPoint(x: center + width, y: 0)))
          }
          sweep.addFilter(.shadow(color: accent, radius: 5, options: .shadowOnly))
          for run in ingredients { sweep.draw(run) }
        }
      }
    }

    for run in runs { context.draw(run) }
  }
}
