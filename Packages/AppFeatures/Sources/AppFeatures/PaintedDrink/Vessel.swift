import RecipeKit
import SwiftUI

/// One glass of the painted kit: its side profile plus what the layers need to dress it (where
/// the liquid sits, how it's finished, where garnishes hang). Every `RecipeKit.Glass` maps to one.
struct Vessel {
  typealias Kind = PaintedGlass

  enum Finish { case glass, cutGlass, silver, copper, glaze, clay }

  /// Half-width (fraction of the width, 0.5 = widest) at unit heights from the rim (0) to the
  /// foot (1). Interpolated smoothly; add points where the outline turns sharply.
  var profile: [(y: CGFloat, x: CGFloat)]
  /// Height / width.
  var aspect: CGFloat
  /// Height relative to the tallest glass.
  var scale: CGFloat
  /// Unit height of the inside floor of the bowl.
  var bowlBottom: CGFloat
  /// Liquid line range, unit height: `fill.upperBound` for a short pour … `lowerBound` when full.
  var fill: ClosedRange<CGFloat>
  /// Typical drink volume (ml) that fills it to the top of the range.
  var capacity: Double
  var finish: Finish = .glass
  var handle = false
  /// Where rim garnishes sit, as an angle on the rim ellipse (0 = right, -π/2 = back).
  var rimAngle: Double = -0.25
  /// Where the stem starts (stemmed glasses).
  var stemTop: CGFloat? = nil
  /// Cut glass: the cross-section is a polygon with this many sides (a corner at each side of
  /// the silhouette), so rims, the foot and the facet edges come out faceted.
  var facets: Int? = nil

  /// Angles of the polygon's corners on the cross-section ellipse.
  var facetAngles: [Double] {
    guard let n = facets else { return [] }
    return (0..<n).map { Double($0) * 2 * .pi / Double(n) }
  }

  var isOpaque: Bool { [.silver, .copper, .glaze, .clay].contains(finish) }
  var isStemmed: Bool { stemTop != nil }

  func half(_ y: CGFloat) -> CGFloat {
    let p = profile
    guard let next = p.firstIndex(where: { $0.y >= y }) else { return p.last!.x }
    guard next > 0 else { return p[0].x }
    let i = next - 1
    let t = (y - p[i].y) / max(0.0001, p[i + 1].y - p[i].y)
    // Catmull-Rom through the points, clamped so sharp corners don't overshoot.
    let p0 = p[max(0, i - 1)].x
    let p1 = p[i].x
    let p2 = p[i + 1].x
    let p3 = p[min(p.count - 1, i + 2)].x
    let t2 = t * t
    let t3 = t2 * t
    let v =
      0.5
      * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2
        + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
    return max(min(p1, p2) - 0.02, min(max(p1, p2) + 0.02, v))
  }

  // MARK: The kit

  static func of(_ kind: Kind) -> Vessel {
    switch kind {
    case .oldFashioned:
      // Cut-crystal old-fashioned: octagonal, a slight flare, a thick faceted base.
      Vessel(
        profile: [(0, 0.5), (0.12, 0.488), (0.7, 0.468), (0.77, 0.478), (0.92, 0.478), (1, 0.462)],
        aspect: 0.96, scale: 0.47, bowlBottom: 0.76, fill: 0.24...0.42, capacity: 200,
        finish: .cutGlass, rimAngle: -0.3, facets: 8)
    case .doubleRocks:
      Vessel(
        profile: [(0, 0.5), (0.5, 0.475), (0.86, 0.478), (1, 0.46)], aspect: 0.82, scale: 0.47,
        bowlBottom: 0.84, fill: 0.22...0.45, capacity: 260, finish: .cutGlass, rimAngle: -0.3)
    case .highball:
      Vessel(
        profile: [(0, 0.5), (0.5, 0.485), (0.92, 0.47), (1, 0.46)], aspect: 2.25, scale: 0.92,
        bowlBottom: 0.92, fill: 0.08...0.3, capacity: 300, rimAngle: -0.15)
    case .coupe:
      Vessel(
        profile: [
          (0, 0.5), (0.06, 0.495), (0.14, 0.46), (0.22, 0.37), (0.28, 0.22), (0.31, 0.1),
          (0.33, 0.035), (0.36, 0.024), (0.86, 0.022), (0.93, 0.08), (0.97, 0.26), (1, 0.32),
        ], aspect: 1.15, scale: 0.6, bowlBottom: 0.29, fill: 0.05...0.13, capacity: 130,
        rimAngle: -0.2, stemTop: 0.33)
    case .martini:
      Vessel(
        profile: [
          (0, 0.5), (0.1, 0.38), (0.2, 0.26), (0.3, 0.14), (0.38, 0.045), (0.41, 0.024),
          (0.88, 0.022), (0.94, 0.1), (0.98, 0.26), (1, 0.3),
        ], aspect: 1.08, scale: 0.62, bowlBottom: 0.38, fill: 0.04...0.12, capacity: 120,
        rimAngle: -0.15, stemTop: 0.39)
    case .flute:
      Vessel(
        profile: [
          (0, 0.4), (0.12, 0.45), (0.35, 0.44), (0.52, 0.36), (0.6, 0.18), (0.63, 0.06),
          (0.65, 0.035), (0.9, 0.032), (0.95, 0.2), (1, 0.42),
        ], aspect: 3.4, scale: 0.92, bowlBottom: 0.6, fill: 0.06...0.2, capacity: 160,
        rimAngle: -0.1, stemTop: 0.63)
    case .wine:
      Vessel(
        profile: [
          (0, 0.37), (0.12, 0.45), (0.26, 0.49), (0.38, 0.45), (0.47, 0.3), (0.52, 0.12),
          (0.55, 0.035), (0.58, 0.024), (0.9, 0.022), (0.95, 0.2), (1, 0.38),
        ], aspect: 1.75, scale: 0.85, bowlBottom: 0.51, fill: 0.16...0.32, capacity: 260,
        rimAngle: -0.25, stemTop: 0.55)
    case .copo:
      Vessel(
        profile: [
          (0, 0.4), (0.14, 0.48), (0.3, 0.5), (0.46, 0.43), (0.55, 0.25), (0.6, 0.08),
          (0.63, 0.035), (0.88, 0.032), (0.94, 0.2), (1, 0.36),
        ], aspect: 1.4, scale: 0.78, bowlBottom: 0.58, fill: 0.08...0.25, capacity: 280,
        rimAngle: -0.25, stemTop: 0.61)
    case .goblet:
      Vessel(
        profile: [
          (0, 0.5), (0.18, 0.49), (0.34, 0.43), (0.44, 0.3), (0.5, 0.1), (0.53, 0.04),
          (0.88, 0.036), (0.94, 0.2), (1, 0.36),
        ], aspect: 1.05, scale: 0.62, bowlBottom: 0.47, fill: 0.08...0.2, capacity: 200,
        rimAngle: -0.25, stemTop: 0.51)
    case .hurricane:
      Vessel(
        profile: [
          (0, 0.43), (0.16, 0.36), (0.34, 0.42), (0.5, 0.47), (0.64, 0.44), (0.76, 0.3),
          (0.82, 0.1), (0.85, 0.05), (0.9, 0.05), (0.95, 0.24), (1, 0.4),
        ], aspect: 2.1, scale: 1, bowlBottom: 0.8, fill: 0.06...0.22, capacity: 420,
        rimAngle: -0.2, stemTop: 0.83)
    case .irishCoffee:
      Vessel(
        profile: [
          (0, 0.42), (0.5, 0.42), (0.6, 0.38), (0.66, 0.24), (0.7, 0.06), (0.72, 0.04),
          (0.88, 0.04), (0.94, 0.22), (1, 0.38),
        ], aspect: 1.55, scale: 0.78, bowlBottom: 0.68, fill: 0.05...0.1, capacity: 220,
        handle: true, stemTop: 0.71)
    case .tiki:
      Vessel(
        profile: [(0, 0.45), (0.2, 0.48), (0.5, 0.5), (0.8, 0.48), (1, 0.44)], aspect: 1.6,
        scale: 0.82, bowlBottom: 0.92, fill: 0.06...0.12, capacity: 350, finish: .glaze,
        rimAngle: -0.2)
    case .julepCup:
      Vessel(
        profile: [(0, 0.5), (0.4, 0.45), (0.86, 0.4), (0.92, 0.42), (1, 0.43)], aspect: 1.15,
        scale: 0.62, bowlBottom: 0.9, fill: 0.06...0.12, capacity: 300, finish: .silver,
        rimAngle: -0.25)
    case .copperMug:
      Vessel(
        profile: [(0, 0.46), (0.5, 0.5), (1, 0.46)], aspect: 1.0, scale: 0.55, bowlBottom: 0.92,
        fill: 0.06...0.14, capacity: 350, finish: .copper, handle: true, rimAngle: -0.3)
    case .clayCup:
      Vessel(
        profile: [(0, 0.5), (0.6, 0.44), (1, 0.38)], aspect: 0.85, scale: 0.45, bowlBottom: 0.88,
        fill: 0.08...0.16, capacity: 250, finish: .clay, rimAngle: -0.3)
    }
  }
}

/// The glasses of the painted kit. Every `RecipeKit.Glass` maps to one; the cocktail glass splits
/// into a coupe and the V-shaped martini glass.
public enum PaintedGlass: Hashable, Sendable, CaseIterable {
  case oldFashioned, doubleRocks, highball, coupe, martini, flute, wine, copo, goblet, hurricane
  case irishCoffee, tiki, julepCup, copperMug, clayCup

  public init(_ glass: RecipeKit.Glass, recipeID: String = "") {
    self =
      switch glass {
      case .rocks: .oldFashioned
      case .doubleRocks: .doubleRocks
      case .highball: .highball
      // The style guide: a coupe by default, the V glass only where the drink is iconic in one.
      case .cocktail:
        ["iba.dry-martini", "iba.vesper", "iba.cosmopolitan"].contains(recipeID)
          ? .martini : .coupe
      case .flute: .flute
      case .wine: .wine
      case .copo: .copo
      case .goblet: .goblet
      case .hurricane: .hurricane
      case .irishCoffee: .irishCoffee
      case .tiki: .tiki
      case .julepCup: .julepCup
      case .copperMug: .copperMug
      case .clayCup: .clayCup
      }
  }
}
