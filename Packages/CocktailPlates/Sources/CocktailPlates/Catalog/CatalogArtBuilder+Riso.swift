import Foundation

extension CatalogArtBuilder {
  /// Profiles in radius/height pairs, from the heel up. Keep straights between
  /// short transitions so the shoulders and lip still read in a list row.
  func risoShape(_ vessel: CatalogArtSpec.Vessel) -> VesselShape {
    var shape = VesselShape.of(vessel)
    func bottle(_ side: [P2], _ low: Double, _ high: Double, _ neck: Double, _ top: Double) {
      shape.side = side
      shape.label = (low, high)
      shape.cap = (neck, top, side.last!.x * 1.16)
    }
    switch (spec.printStyle, vessel) {
    case (.grain, _):
      bottle(
        [
          P2(0.124, 0), P2(0.14, 0.018), P2(0.14, 0.064), P2(0.14, 0.55), P2(0.138, 0.64),
          P2(0.125, 0.66), P2(0.055, 0.69), P2(0.045, 0.72), P2(0.044, 0.89),
        ], 0.13, 0.53, 0.88, 0.995)
    case (.juniper, _):
      bottle(
        [
          P2(0.164, 0), P2(0.184, 0.018), P2(0.187, 0.06), P2(0.194, 0.49), P2(0.193, 0.55),
          P2(0.17, 0.585), P2(0.078, 0.62), P2(0.053, 0.65), P2(0.052, 0.768),
        ], 0.092, 0.515, 0.76, 0.84)
    case (.malt, .squat), (.citrus, .decanter):
      bottle(
        [
          P2(0.172, 0), P2(0.192, 0.023), P2(0.193, 0.06), P2(0.2, 0.422), P2(0.198, 0.46),
          P2(0.181, 0.48), P2(0.08, 0.52), P2(0.061, 0.55), P2(0.058, 0.675),
        ], 0.091, 0.415, 0.67, 0.755)
    case (.agave, .shouldered), (.cane, .tall):
      bottle(
        [
          P2(0.145, 0), P2(0.158, 0.02), P2(0.158, 0.09), P2(0.176, 0.445), P2(0.172, 0.51),
          P2(0.14, 0.565), P2(0.069, 0.62), P2(0.052, 0.66), P2(0.048, 0.81),
        ], 0.11, 0.48, 0.805, 0.89)
    case (.aperitif, _):
      bottle(
        [
          P2(0.137, 0), P2(0.154, 0.02), P2(0.154, 0.07), P2(0.154, 0.51), P2(0.15, 0.56),
          P2(0.124, 0.61), P2(0.066, 0.65), P2(0.048, 0.708), P2(0.045, 0.84),
        ], 0.19, 0.49, 0.835, 0.925)
    case (.herb, .round), (.coffee, .round):
      bottle(
        [
          P2(0.158, 0), P2(0.176, 0.018), P2(0.177, 0.084), P2(0.184, 0.398), P2(0.17, 0.482),
          P2(0.117, 0.55), P2(0.063, 0.582), P2(0.05, 0.61), P2(0.048, 0.716),
        ], 0.09, 0.414, 0.71, 0.79)
    case (_, .round):
      bottle(
        [
          P2(0.147, 0), P2(0.171, 0.025), P2(0.197, 0.14), P2(0.2, 0.315), P2(0.172, 0.416),
          P2(0.072, 0.521), P2(0.045, 0.566), P2(0.044, 0.705),
        ], 0.102, 0.36, 0.70, 0.77)
    case (_, .decanter):
      bottle(
        [
          P2(0.178, 0), P2(0.218, 0.034), P2(0.23, 0.092), P2(0.232, 0.24), P2(0.21, 0.31),
          P2(0.118, 0.385), P2(0.074, 0.41), P2(0.058, 0.445), P2(0.055, 0.507),
        ], 0.068, 0.304, 0.5, 0.625)
    case (_, .bitters):
      bottle(
        [
          P2(0.079, 0), P2(0.094, 0.014), P2(0.096, 0.055), P2(0.096, 0.32),
          P2(0.091, 0.35), P2(0.069, 0.375), P2(0.042, 0.394), P2(0.036, 0.416), P2(0.036, 0.472),
        ], 0.056, 0.306, 0.468, 0.545)
      shape.labelLift = 0
    case (_, .wine):
      shape.label = (0.105, 0.433)
    case (_, .sparkling):
      shape.label = (0.09, 0.37)
    case (_, .jar):
      shape.label = (0.071, 0.265)
    case (_, .milk):
      shape.label = (0.066, 0.291)
    case (_, .soda), (_, .beer):
      shape.label = (0.052, vessel == .soda ? 0.225 : 0.327)
    case (_, .swingTop):
      shape.label = (0.069, 0.321)
    default: break
    }
    if let cap = shape.cap, ![.jar, .milk, .vial].contains(vessel) {
      // Sealed bottles have only a little headspace at the neck.
      shape.fill = cap.y0 - (vessel == .sparkling ? 0.01 : 0.052)
    }
    return shape
  }

  /// A few large shapes carry the bottle at 58pt. Use a second ink only on
  /// the shaded edge, leaving a saturated, uninterrupted field for the liquid.
  func risoGlass(_ shape: VesselShape, _ body: Lathe, _ v: PlateView) -> [PlateNode] {
    let glass = spec.glass ?? key
    let rim = glass.mix(paper, 0.32)
    let inner = Lathe(points: body.pts.map { P2(max(0, $0.x - shape.t), $0.y) })
    let low = shape.floor, high = shape.fill
    let side = body.between(0.012, body.top.y)
    let liquid = spec.liquid ?? paper
    let clear = spec.opacity < 0.12 && liquid.b > 175
    let tint =
      spec.glass.map { liquid.mix($0, $0 == CatalogInk.bottleGreen ? 0.91 : 0.62) } ?? liquid
    let base = clear ? glass.mix(PlateColor("#85bbce"), 0.32) : tint
    let dark = base.mix(PlateColor("#110f21"), 0.6)
    var fills: [PlateNode] = []
    func area(_ points: [P2], _ colour: PlateColor, _ alpha: Double = 1) {
      fills.append(
        .path(PathData(points, closed: true), paint(fill: .color(colour), fillOpacity: alpha)))
    }
    func line(_ points: [P2], _ colour: PlateColor, _ width: Double, _ alpha: Double) {
      fills.append(
        .path(
          PathData(points),
          paint(fill: .empty, stroke: colour, width: width, strokeOpacity: alpha, roundCap: true)))
    }
    area(body.silhouette(v), glass, spec.glass == nil ? 0.21 : 0.45)
    if spec.liquid != nil {
      let wall = inner.between(low, high)
      area(inner.silhouette(v, from: low, to: high), base, clear ? 0.43 : 0.97)
      area(bandOf(v, wall, 0, 0.67), dark, 0.54)
      area(bandOf(v, wall, 2.59, 3.08), dark, 0.46)
      let screen = dots(dark, size: 3.8, rotation: 20, radius: 1.16)
      fills.append(
        .path(
          PathData(bandOf(v, wall, 0.66, 1.05), closed: true),
          paint(fill: .ref(screen), fillOpacity: 0.66)))
      area(v.ring(inner.r(high), high, 0, tau), tint.mix(paper, 0.4), 0.53)
      line(v.ring(inner.r(low), low, 0.1, .pi - 0.1), base.mix(paper, 0.32), 1.45, 0.8)
      line(v.ring(body.r(0.012), 0.012, 0.15, .pi - 0.25), rim, 1.12, 0.75)
    }
    var result = [solidPass(fills)]
    if spec.contents == .cubes {
      // Packed sugar against the glass. Leave just the headspace clear.
      let sugar = PathData(inner.silhouette(v, from: low, to: high), closed: true)
      let ivory = PlateColor("#fff6dc"), shade = PlateColor("#aca49d")
      let wall = inner.between(low, high)
      result.append(.path(sugar, paint(fill: .color(shade))))
      result.append(
        solidPass([
          .path(sugar, paint(fill: .color(ivory.mix(shade, 0.27)))),
          .path(
            PathData(v.ring(inner.r(high), high, 0, tau), closed: true), paint(fill: .color(ivory))),
          .path(PathData(bandOf(v, wall, 0, 0.83), closed: true), paint(fill: .ref(dots(shade)))),
        ]))
    } else if let contents = spec.contents {
      result += self.contents(contents, inner, shape, v)
    }
    fills.removeAll(keepingCapacity: true)
    // Broad reflected colour at the shoulder, slit of light on the return.
    area(bandOf(v, side, 2.44, 2.75), rim, clear ? 0.58 : 0.19)
    area(bandOf(v, side, 2.73, 2.79), paper, 0.56)
    area(bandOf(v, side, 0.24, 0.38), rim, 0.36)
    line(meridian(v, side, 0.51), rim, 0.92, 0.56)
    if clear {
      line(meridian(v, side, 2.74), paper, 1.8, 0.83)
      line(meridian(v, side, 0.31), rim, 1.6, 0.8)
      let foot = body.between(0.007, low)
      area(bandOf(v, foot, 0.25, 2.94), rim, 0.36)
    }
    if let cap = shape.cap, spec.cap != .lid && spec.cap != .foil {
      let r = body.r(cap.y0)
      let y = cap.y0 - min(0.025, r * 0.48)
      let ledge = Lathe(points: [
        P2(r, y), P2(r * 1.21, y + 0.004), P2(r * 1.21, cap.y0), P2(r, cap.y0 + 0.002),
      ])
      area(ledge.silhouette(v), rim, 0.47)
      line(v.ring(r * 1.19, y + 0.005, 0, .pi), paper, 0.95, 0.61)
    }
    if let cap = shape.cap, [.screw, .cork].contains(spec.cap), spec.printStyle != nil {
      let neck = body.between(cap.y0 - 0.088, cap.y0 - 0.041)
      let ribbon = spec.printStyle == .juniper ? PlateColor("#298c81") : spec.label?.band ?? rim
      area(bandOf(v, neck, 0, .pi), ribbon, 0.94)
      for p in [neck.first!, neck.last!] { line(v.ring(p.x, p.y, 0, .pi), paper, 0.85, 0.88) }
      area(bandOf(v, neck, 0, 0.68), dark, 0.47)
    }
    if spec.printStyle == .aperitif
      || spec.subject == .vessel(.decanter) || spec.printStyle == .malt
    {
      if let band = shape.label {
        let cut = body.between(0.018, band.y0 - 0.005)
        for k in 0..<13 {
          let a = 0.24 + 0.22 * Double(k)
          area(bandOf(v, cut, a, a + 0.058), paper, 0.25)
          line(meridian(v, cut, a + 0.069), dark, 1.2, 0.63)
        }
      }
    }
    result.append(solidPass(fills))
    return result
  }
}
