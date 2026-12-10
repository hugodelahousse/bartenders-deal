import CocktailPlates
import SwiftUI

extension View {
  /// In the riso skin, prints this fill like the plates: the same grain, with the page showing
  /// through its gaps. Nothing in other skins. Put it on fills, not on text.
  public func printGrain() -> some View {
    modifier(PrintGrain())
  }
}

private struct PrintGrain: ViewModifier {
  /// How much ink is left in the grain's gaps: enough that text on the fill stays crisp.
  static let floor = 0.75

  func body(content: Content) -> some View {
    if Skin.current == .riso {
      content.mask {
        ZStack {
          Color.white.opacity(Self.floor)
          Image(decorative: Self.tile, scale: 3)
            .resizable(resizingMode: .tile)
            .luminanceToAlpha()
        }
      }
    } else {
      content
    }
  }

  /// One 96 pt tile of grain at @3x, made once; tiling hides in the speckle.
  private static let tile = PlateTexture.grain(pixels: 288, scale: 3)
}
