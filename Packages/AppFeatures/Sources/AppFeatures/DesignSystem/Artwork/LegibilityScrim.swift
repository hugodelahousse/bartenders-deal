import SwiftUI

/// Darkening behind text on artwork. Sized to the text it backs, so it grows with Dynamic Type,
/// and strong enough that `textPrimary` and `accent` pass WCAG AA on pure white art
/// (see `ScrimTests`). On dark, photo-real art it is invisible: the art is already that dark.
///
/// Shape: transparent → `textFloor` across `fade` points above the text, then `textFloor` →
/// `edge` across the text itself.
public enum LegibilityScrim {
  /// Scrim opacity where text starts. 0.72 keeps tungsten 12 pt caps ≥ 4.5:1 over white.
  public static let textFloor: Double = 0.72
  /// Opacity at the card's edge.
  public static let edge: Double = 0.9
  /// Default fade length above the text.
  public static let fade: CGFloat = 120
}

extension View {
  /// Backs this text block with a scrim that extends `fade` points above it and to the clip
  /// edges of the container. Put it on the text block, inside a clipped container.
  public func legibilityScrim(
    fade: CGFloat = LegibilityScrim.fade,
    bleed: EdgeInsets = .init(
      top: 0, leading: 200, bottom: 200, trailing: 200)
  ) -> some View {
    background {
      VStack(spacing: 0) {
        LinearGradient(
          stops: [
            .init(color: .clear, location: 0),
            .init(color: .black.opacity(LegibilityScrim.textFloor * 0.55), location: 0.55),
            .init(color: .black.opacity(LegibilityScrim.textFloor), location: 1),
          ], startPoint: .top, endPoint: .bottom
        )
        .frame(height: fade)
        LinearGradient(
          colors: [
            .black.opacity(LegibilityScrim.textFloor), .black.opacity(LegibilityScrim.edge),
          ], startPoint: .top, endPoint: .bottom)
      }
      .padding(.top, -fade)
      .padding(.leading, -bleed.leading)
      .padding(.trailing, -bleed.trailing)
      .padding(.bottom, -bleed.bottom)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
    }
  }

  /// Text sitting directly on artwork: scrim-backed and with a soft shadow for edge cases
  /// (bright specular highlights right under a glyph).
  func textOnArt() -> some View {
    shadow(Theme.Elevation.textOnArt)
  }
}

/// Fades art out at the top (under the status bar and nav buttons) and into the page at the
/// bottom. Used by full-bleed heroes.
public struct EdgeFade: View {
  public var top: Double = 0.35
  public var topLength: CGFloat = 0.18
  /// Where the bottom fade starts, as a fraction of the height.
  public var bottomStart: CGFloat = 0.55

  public init(top: Double = 0.35, topLength: CGFloat = 0.18, bottomStart: CGFloat = 0.55) {
    self.top = top
    self.topLength = topLength
    self.bottomStart = bottomStart
  }

  public var body: some View {
    LinearGradient(
      stops: [
        .init(color: .black.opacity(top), location: 0),
        .init(color: .clear, location: topLength),
        .init(color: .clear, location: bottomStart),
        .init(color: .black, location: 1),
      ], startPoint: .top, endPoint: .bottom
    )
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}
