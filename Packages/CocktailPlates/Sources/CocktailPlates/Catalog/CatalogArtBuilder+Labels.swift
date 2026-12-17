import Foundation

extension CatalogArtBuilder {
  /// Paper stocks and die cuts follow the family of bottle. The artwork and
  /// type use the same coordinates, projected onto the curve of the glass.
  func risoLabel(
    _ label: CatalogArtSpec.Label, _ body: Lathe, _ band: (y0: Double, y1: Double), lift: Double,
    _ v: PlateView
  ) -> [PlateNode] {
    enum Cut { case arch, oval, ticket, wrap, diamond }
    let navy = PlateColor("#162336")
    let accent = label.band ?? spec.capColor
    let spot = accent.mix(navy, 0.35)
    let family = spec.printStyle
    let cut: Cut
    let stock: PlateColor
    let ink: PlateColor
    let colour: PlateColor
    switch (spec.subject, family) {
    case (.vessel(.milk), _), (.vessel(.jar), _), (.vessel(.soda), _), (.vessel(.beer), _):
      cut = .oval; stock = paper; ink = navy; colour = spot
    case (.vessel(.swingTop), _), (.vessel(.vial), _):
      cut = .ticket; stock = paper; ink = navy; colour = spot
    case (.vessel(.bitters), _):
      cut = .wrap; stock = paper; ink = navy; colour = spot
    case (.vessel(.sparkling), _), (_, .orchard):
      cut = .oval; stock = PlateColor("#192c2c"); ink = paper; colour = CatalogInk.brass
    case (_, .juniper):
      cut = .arch; stock = paper; ink = PlateColor("#15384c"); colour = PlateColor("#347662")
    case (_, .malt), (_, .coffee):
      cut = .ticket; stock = PlateColor("#301d22"); ink = paper; colour = PlateColor("#f1ae4a")
    case (_, .agave):
      cut = .ticket; stock = PlateColor("#efe1b7"); ink = PlateColor("#163736");
      colour = PlateColor("#24846d")
    case (_, .cane):
      cut = .oval; stock = PlateColor("#f9dd9a"); ink = PlateColor("#273444");
      colour = PlateColor("#cb482c")
    case (_, .aperitif):
      cut = .wrap; stock = PlateColor("#142446"); ink = paper; colour = CatalogInk.sunflower
    case (_, .herb):
      cut = .arch; stock = PlateColor("#ece0ad"); ink = PlateColor("#243833"); colour = spot
    case (_, .grain):
      cut = .wrap; stock = PlateColor("#cbdfeb"); ink = PlateColor("#123661");
      colour = label.band ?? PlateColor("#2760a1")
    case (_, .berry), (_, .citrus):
      cut = .diamond; stock = paper; ink = navy; colour = spot
    case (_, .fortified):
      cut = .arch; stock = paper; ink = navy; colour = spot
    default:
      cut = .wrap; stock = paper; ink = navy; colour = spot
    }
    let half = (band.y1 - band.y0) / 2, mid = band.y0 + half
    let w = (body.r(mid) + lift) * v.s * (cut == .wrap ? 0.995 : 0.91)
    let h = half * cosTilt * v.s
    func point(_ x: Double, _ y: Double) -> P2 {
      let height = mid - y * half, r = body.r(height) + lift
      let longitude = x * (cut == .wrap ? 0.995 : 0.91)
      return v.p(V3(r * longitude, height, r * sqrt(max(0, 1 - longitude * longitude))))
    }
    func edge(_ scale: Double) -> [P2] {
      if cut == .oval {
        return (0..<96).map { i in
          let a = tau * Double(i) / 96
          return point(cos(a) * scale, sin(a) * scale)
        }
      }
      func end(_ x: Double, upper: Bool) -> Double {
        switch cut {
        case .ticket: return 1 - 0.24 * max(0, (x - 0.80) / 0.2)
        case .arch: return upper ? 0.58 + 0.42 * sqrt(1 - x * x) : 0.94 - 0.07 * x * x
        case .diamond: return 1 - 0.61 * x
        case .wrap, .oval: return 1
        }
      }
      let xs = (0...48).map { Double($0) / 24 - 1 }
      return xs.map { point(scale * $0, -scale * end(abs($0), upper: true)) }
        + xs.reversed().map { point(scale * $0, scale * end(abs($0), upper: false)) }
    }
    let edgePoints = edge(1)
    var o: [PlateNode] = [.path(PathData(edgePoints, closed: true), paint(fill: .color(stock)))]
    func stroke(_ pts: [P2], _ c: PlateColor, _ weight: Double, closed: Bool = false) {
      o.append(
        .path(
          PathData(pts, closed: closed),
          paint(fill: .empty, stroke: c, width: weight, roundJoin: true, roundCap: true)))
    }
    stroke(edge(0.93), colour, 1.25, closed: true)
    if cut == .ticket || cut == .arch { stroke(edge(0.87), colour, 0.52, closed: true) }
    if cut == .wrap {
      for sign in [-1.0, 1.0] {
        let line = (0...32).map { point((Double($0) / 16 - 1) * 0.93, sign * 0.82) }
        stroke(line, colour, 1.75)
      }
    }
    // The mark sits in its own field above the name. Leave the centre
    // unbroken even where the paper wraps almost round to the back.
    if spec.subject == .vessel(.bitters) {
      for sign in [-1.0, 1.0] {
        for k in 0...3 {
          let y = sign * (0.65 + Double(k) * 0.036)
          let r = k == 0 ? 0.44 : 0.71
          stroke((0...16).map { point((Double($0) / 8 - 1) * r, y) }, ink, 0.66)
        }
      }
    }
    let scale = min(h * 0.29, w * 0.25)
    let center = point(0, -0.43)
    o += emblem(center, scale, colour, ink)
    let text = label.word
    let tracking = 0.03
    let advance = PlateFonts.width(text, face: .condensed, size: 32, spacing: 32 * tracking) / 32
    let size = min(h * 0.60, w * (cut == .diamond ? 1.31 : 1.54) / max(1, advance))
    o.append(
      .text(
        text, point(0, 0.115) + P2(0, 0.36 * size),
        PlateStyle(
          fill: .color(ink), face: .condensed, fontSize: size, letterSpacing: size * tracking,
          anchor: .middle)))
    for side in [-1.0, 1.0] {
      stroke([point(side * 0.085, 0.57), point(side * 0.4, 0.57)], colour, 1.05)
    }
    o.append(.circle(point(0, 0.57), min(w, h) * 0.037, paint(fill: .color(colour))))
    let screen = dots(ink.mix(stock, 0.5), size: 3.1, rotation: 19, radius: 0.86)
    let flank = [point(0.69, -1), point(1, -1), point(1, 1), point(0.69, 1)]
    o.append(
      .group(
        [.path(PathData(flank, closed: true), paint(fill: .ref(screen)))],
        PlateStyle(clip: clip(edgePoints))))
    return [solidPass(o)]
  }

  private func emblem(_ c: P2, _ size: Double, _ colour: PlateColor, _ ink: PlateColor)
    -> [PlateNode]
  {
    var nodes: [PlateNode] = []
    func p(_ x: Double, _ y: Double) -> P2 { c + P2(x, y) * size }
    func disk(_ x: Double, _ y: Double, _ r: Double, _ col: PlateColor) {
      nodes.append(.circle(p(x, y), size * r, paint(fill: .color(col))))
    }
    func stem(_ points: [P2], _ width: Double = 0.12) {
      nodes.append(
        .path(
          PathData(points), paint(fill: .empty, stroke: colour, width: size * width, roundCap: true)
        ))
    }
    func blade(_ from: P2, _ to: P2, _ width: Double, _ col: PlateColor) {
      let delta = to - from, normal = P2(-delta.y, delta.x) * width
      let middle = from + delta * 0.46
      let panel = [from, middle + normal, to, middle - normal * 0.65]
      nodes.append(.path(PathData(panel, closed: true), paint(fill: .color(col))))
    }
    switch spec.printStyle {
    case .agave:
      for k in -3...3 {
        let a = Double(k) * 0.43
        blade(
          p(0, 0.8), p(1.7 * sin(a), 0.65 - 1.65 * cos(a)), 0.118,
          k.isMultiple(of: 2) ? ink : colour)
      }
    case .juniper, .berry, .orchard, .herb:
      for sign in [-1.0, 1.0] {
        stem([p(0, 0.75), p(sign * 0.68, 0), p(sign * 0.93, -0.85)])
        for i in 0...3 {
          let x = Double(i) * 0.17 + 0.3, y = 0.39 - Double(i) * 0.27
          blade(p(sign * x, y), p(sign * (x + 0.72), y - 0.34), 0.24, colour)
        }
      }
      disk(-0.26, 0.03, 0.27, ink); disk(0.26, 0.02, 0.25, ink); disk(0, -0.46, 0.27, ink)
    case .malt, .grain:
      for k in -1...1 {
        let x = Double(k) * 0.54
        stem([p(0, 0.82), p(x, -0.74)], 0.09)
        for j in 0...3 {
          let y = 0.4 - Double(j) * 0.29
          let start = x * (0.82 - y) / 1.56
          let sign = j.isMultiple(of: 2) ? 1.0 : -1.0
          blade(p(start, y), p(start + 0.27 * sign, y - 0.46), 0.22, colour)
        }
      }
    case .coffee:
      nodes.append(
        .path(
          PathData(ellipsePoints(c, 0.59 * size, 0.85 * size, 0.65), closed: true),
          paint(fill: .color(colour))))
      nodes.append(
        .path(
          PathData([p(-0.42, 0.6), p(0.1, 0.1), p(0, -0.24), p(0.46, -0.61)]),
          paint(fill: .empty, stroke: ink, width: 0.13 * size)))
    case .cane, .aperitif, .citrus:
      disk(0, 0, 0.58, colour)
      for i in 0..<13 {
        let a = Double(i) * tau / 13
        stem([p(0.74 * cos(a), 0.74 * sin(a)), p(1.00 * cos(a), 1.00 * sin(a))], 0.095)
      }
      for sign in [-1.0, 1.0] { stem([p(sign * 1.21, 0), p(sign * 1.68, 0)], 0.105) }
    default:
      for k in 0..<8 {
        let a = Double(k) * tau / 8
        blade(c, p(cos(a), sin(a)), k.isMultiple(of: 2) ? 0.18 : 0.105, colour)
      }
    }
    return nodes
  }
}
