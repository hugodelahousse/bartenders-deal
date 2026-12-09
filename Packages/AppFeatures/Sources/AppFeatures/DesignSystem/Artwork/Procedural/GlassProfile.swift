import RecipeKit
import SwiftUI

/// Side-view silhouette of a glass in unit space: x is a fraction of the glass width measured
/// from the center line (0.5 = the widest edge), y a fraction of its height from the rim (0) to
/// the foot (1). Only the right half is listed; drawing mirrors it and smooths it through
/// `side`.
struct GlassProfile {
  /// Width / height of the glass.
  var aspect: CGFloat
  /// Visual weight: how much of the frame the glass covers, relative to a rocks glass. Glasses
  /// are sized by area (not height), so tall and wide glasses feel balanced next to each other.
  var weight: CGFloat = 1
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

  /// `bowl` resampled along a Catmull-Rom curve (phantom end points keep straight walls
  /// straight), dense enough to interpolate linearly.
  var side: [CGPoint] {
    guard bowl.count > 2 else { return bowl }
    var points = [bowl[0]]
    let n = bowl.count
    func at(_ i: Int) -> CGPoint {
      if i < 0 { return CGPoint(x: 2 * bowl[0].x - bowl[1].x, y: 2 * bowl[0].y - bowl[1].y) }
      if i >= n {
        return CGPoint(
          x: 2 * bowl[n - 1].x - bowl[n - 2].x, y: 2 * bowl[n - 1].y - bowl[n - 2].y)
      }
      return bowl[i]
    }
    for i in 0..<(n - 1) {
      let p0 = at(i - 1)
      let p1 = at(i)
      let p2 = at(i + 1)
      let p3 = at(i + 2)
      for k in 1...8 {
        let t = CGFloat(k) / 8
        let t2 = t * t
        let t3 = t2 * t
        func c(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> CGFloat {
          0.5
            * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d)
              * t3)
        }
        points.append(CGPoint(x: c(p0.x, p1.x, p2.x, p3.x), y: c(p0.y, p1.y, p2.y, p3.y)))
      }
    }
    return points
  }

  static func of(_ glass: RecipeKit.Glass, vShaped: Bool = false) -> GlassProfile {
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    return switch glass {
    case .cocktail where vShaped:
      GlassProfile(
        aspect: 0.92, weight: 1.15, bowl: [p(0.5, 0), p(0.025, 0.42)], foot: 0.3, fill: 0.1)
    case .cocktail:
      // Coupe: the default cocktail glass in the paintings.
      GlassProfile(
        aspect: 0.86, weight: 1.15,
        bowl: [p(0.5, 0), p(0.47, 0.13), p(0.37, 0.27), p(0.18, 0.355), p(0.03, 0.38)],
        foot: 0.29, fill: 0.08)
    case .rocks:
      GlassProfile(
        aspect: 0.98, bowl: [p(0.5, 0), p(0.45, 1)], base: 0.17, fill: 0.3)
    case .doubleRocks:
      GlassProfile(
        aspect: 0.9, weight: 1.08, bowl: [p(0.5, 0), p(0.45, 1)], base: 0.14, fill: 0.22)
    case .highball:
      GlassProfile(
        aspect: 0.47, weight: 1.05, bowl: [p(0.5, 0), p(0.46, 1)], base: 0.07, fill: 0.09)
    case .flute:
      GlassProfile(
        aspect: 0.3, weight: 0.8,
        bowl: [p(0.42, 0), p(0.5, 0.24), p(0.45, 0.45), p(0.22, 0.6), p(0.05, 0.64)],
        foot: 0.78, fill: 0.08)
    case .wine:
      GlassProfile(
        aspect: 0.58, weight: 1.05,
        bowl: [p(0.38, 0), p(0.47, 0.16), p(0.49, 0.3), p(0.38, 0.46), p(0.05, 0.53)],
        foot: 0.42, fill: 0.36)
    case .copo:
      GlassProfile(
        aspect: 0.74, weight: 1.15,
        bowl: [p(0.4, 0), p(0.49, 0.15), p(0.5, 0.3), p(0.38, 0.49), p(0.05, 0.57)], foot: 0.36,
        fill: 0.2)
    case .goblet:
      GlassProfile(
        aspect: 0.8, weight: 1.1,
        bowl: [p(0.5, 0), p(0.49, 0.18), p(0.4, 0.38), p(0.07, 0.5)],
        foot: 0.34, fill: 0.14)
    case .hurricane:
      GlassProfile(
        aspect: 0.46, weight: 1.05,
        bowl: [p(0.45, 0), p(0.37, 0.18), p(0.48, 0.47), p(0.41, 0.7), p(0.12, 0.83)],
        foot: 0.44, fill: 0.08)
    case .irishCoffee:
      GlassProfile(
        aspect: 0.55, weight: 1.05,
        bowl: [p(0.42, 0), p(0.42, 0.52), p(0.33, 0.62), p(0.06, 0.67)],
        foot: 0.38, fill: 0.08, handle: true)
    case .tiki:
      GlassProfile(
        aspect: 0.55, weight: 1.05, bowl: [p(0.45, 0), p(0.5, 0.5), p(0.44, 1)],
        body: RGBA(hex: 0x7A4422))
    case .julepCup:
      GlassProfile(
        aspect: 0.72, bowl: [p(0.5, 0), p(0.41, 0.88), p(0.43, 1)],
        body: RGBA(hex: 0xB8B4AA))
    case .copperMug:
      GlassProfile(
        aspect: 0.74, bowl: [p(0.46, 0), p(0.5, 0.5), p(0.46, 1)],
        body: RGBA(hex: 0xC0602A), handle: true)
    case .clayCup:
      GlassProfile(
        aspect: 0.86, weight: 0.85, bowl: [p(0.5, 0), p(0.38, 1)], body: RGBA(hex: 0x9A4A26))
    }
  }
}
