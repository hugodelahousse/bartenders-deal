import RecipeKit
import SwiftUI

/// Side-view silhouette of a glass in unit space: x is a fraction of the glass width measured
/// from the center line (0.5 = the widest edge), y a fraction of its height from the rim (0) to
/// the foot (1). Only the right half is listed; drawing mirrors it.
struct GlassProfile {
  /// Width / height of the glass.
  var aspect: CGFloat
  /// Height relative to the tallest glass.
  var scale: CGFloat
  /// The vessel, rim → bottom of the bowl.
  var bowl: [CGPoint]
  /// Half-width of the foot for stemmed glasses (the stem runs from the bowl to y = 1).
  var foot: CGFloat? = nil
  /// Thick glass floor of tumblers, in unit y.
  var base: CGFloat = 0
  /// Liquid line, as a fraction of the bowl's depth below the rim.
  var fill: CGFloat = 0.12
  /// Opaque metal or ceramic: the drink isn't visible, the body is drawn in this color.
  var body: RGBA? = nil
  var handle = false

  var bowlBottom: CGFloat { bowl.last?.y ?? 1 }

  static func of(_ glass: RecipeKit.Glass) -> GlassProfile {
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    return switch glass {
    case .cocktail:
      GlassProfile(
        aspect: 0.95, scale: 0.72, bowl: [p(0.5, 0), p(0.02, 0.46)], foot: 0.3, fill: 0.12)
    case .rocks:
      GlassProfile(aspect: 1, scale: 0.52, bowl: [p(0.5, 0), p(0.45, 1)], base: 0.16, fill: 0.32)
    case .doubleRocks:
      GlassProfile(
        aspect: 0.92, scale: 0.64, bowl: [p(0.5, 0), p(0.45, 1)], base: 0.13, fill: 0.25)
    case .highball:
      GlassProfile(aspect: 0.5, scale: 1, bowl: [p(0.5, 0), p(0.46, 1)], base: 0.07, fill: 0.1)
    case .flute:
      GlassProfile(
        aspect: 0.3, scale: 1, bowl: [p(0.5, 0), p(0.46, 0.36), p(0.3, 0.58), p(0.06, 0.64)],
        foot: 0.8, fill: 0.1)
    case .wine:
      GlassProfile(
        aspect: 0.56, scale: 0.95,
        bowl: [p(0.38, 0), p(0.47, 0.17), p(0.48, 0.3), p(0.4, 0.47), p(0.05, 0.56)], foot: 0.42,
        fill: 0.4)
    case .copo:
      GlassProfile(
        aspect: 0.78, scale: 0.95,
        bowl: [p(0.38, 0), p(0.48, 0.15), p(0.5, 0.3), p(0.42, 0.5), p(0.05, 0.6)], foot: 0.36,
        fill: 0.25)
    case .goblet:
      GlassProfile(
        aspect: 0.78, scale: 0.8, bowl: [p(0.5, 0), p(0.49, 0.2), p(0.4, 0.42), p(0.07, 0.52)],
        foot: 0.36, fill: 0.15)
    case .hurricane:
      GlassProfile(
        aspect: 0.48, scale: 1,
        bowl: [p(0.44, 0), p(0.36, 0.18), p(0.47, 0.48), p(0.42, 0.7), p(0.12, 0.84)], foot: 0.42,
        fill: 0.1)
    case .irishCoffee:
      GlassProfile(
        aspect: 0.55, scale: 0.85, bowl: [p(0.42, 0), p(0.42, 0.56), p(0.34, 0.65), p(0.05, 0.69)],
        foot: 0.38, fill: 0.08, handle: true)
    case .tiki:
      GlassProfile(
        aspect: 0.56, scale: 0.85, bowl: [p(0.45, 0), p(0.5, 0.5), p(0.44, 1)],
        body: RGBA(hex: 0x7A4422))
    case .julepCup:
      GlassProfile(
        aspect: 0.7, scale: 0.7, bowl: [p(0.5, 0), p(0.4, 0.9), p(0.43, 1)],
        body: RGBA(hex: 0xC4C0B6))
    case .copperMug:
      GlassProfile(
        aspect: 0.72, scale: 0.68, bowl: [p(0.46, 0), p(0.5, 0.5), p(0.46, 1)],
        body: RGBA(hex: 0xC8642C), handle: true)
    case .clayCup:
      GlassProfile(
        aspect: 0.8, scale: 0.55, bowl: [p(0.5, 0), p(0.38, 1)], body: RGBA(hex: 0xA04C26))
    }
  }
}
