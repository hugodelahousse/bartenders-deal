import RecipeKit
import SwiftUI

/// A painted drink (#46): the glass, liquid, ice and garnish painted from a `PaintedDrink`
/// (recipe data, or hand-built params) with real brush-stroke stamps, in the Low Light look.
/// Painted once per size into a cached bitmap (`PaintedDrinkRenderer`), so redisplaying it, in a
/// list or on the way back to a screen, is just drawing an image.
///
/// By default it loads asynchronously (black until ready; instant when cached). `immediate`
/// paints in place on first display: routes, snapshots and single heroes.
public struct PaintedDrinkView: View {
  public enum Framing: Sendable {
    /// A tall screen: the glass stands a little below the middle with room above it.
    case hero
    /// A card or grid cell: the glass fills more of the frame.
    case card
  }

  let drink: PaintedDrink
  let framing: Framing
  let immediate: Bool
  @State private var image: CGImage?

  public init(recipe: Recipe, framing: Framing = .hero, immediate: Bool = false) {
    self.init(drink: PaintedDrink(recipe: recipe), framing: framing, immediate: immediate)
  }

  public init(drink: PaintedDrink, framing: Framing = .hero, immediate: Bool = false) {
    self.drink = drink
    self.framing = framing
    self.immediate = immediate
  }

  public var body: some View {
    GeometryReader { geo in
      let size = geo.size
      let stageFraming: DrinkStage.Framing = framing == .hero ? .hero : .card
      let key = PaintedDrinkRenderer.key(drink, size: size, framing: stageFraming)
      let shown =
        image
        ?? (immediate ? PaintedDrinkRenderer.image(drink, size: size, framing: stageFraming) : nil)
      ZStack {
        Color.black
        if let shown {
          Image(decorative: shown, scale: PaintedDrinkRenderer.scale).resizable()
        }
      }
      .task(id: key) {
        guard !immediate, size.width >= 1 else { return }
        image = nil
        if let cached = await PaintedDrinkRenderer.cached(key: key) {
          image = cached
        } else {
          image = PaintedDrinkRenderer.image(drink, size: size, framing: stageFraming)
        }
      }
    }
    .accessibilityHidden(true)
  }
}
