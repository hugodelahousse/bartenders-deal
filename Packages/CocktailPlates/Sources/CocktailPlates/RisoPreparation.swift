import CoreGraphics

/// The moving parts of a glass-only Riso print, all registered to the full image.
/// Coordinates are fractions of its width and height, measured from the top left.
public struct RisoPreparation: Sendable {
  public let glass: CGImage
  public let bareGlass: CGImage?
  public let foamCap: CGImage?
  public let foamDots: [CGRect]
  public let halfRim: Bool
  public let iceChips: [RisoIceChip]
  public let liquid: CGImage
  public let color: PlateColor
  public let ice: CGImage?
  /// Back to front, independently of the order in which they fall.
  public let cubes: [RisoIceCube]
  public let packedIce: Bool
  /// Inside wall from right lip to left lip. Extend straight up to admit falling ice.
  public let iceChannel: [CGPoint]
  public let garnish: CGImage?
  public let rim: CGPoint
  public let rimWidth: CGFloat
  public let backRimY: CGFloat
  public let floorY: CGFloat
  public let surfaceY: CGFloat
  private let profile: GlassGeometry
  private let fullHeight: Double
  private let inkOffset: CGPoint

  /// Project the horizontal liquid surface through the same camera as the rim.
  /// Use the radius here, since a coupe widens much faster than a highball.
  public func surface(at fill: Double, in rect: CGRect) -> CGRect {
    let fraction = clamp(fill, 0, 1)
    let radius = profile.rAt(lerp(profile.floorY, fullHeight, fraction))
    let rx = radius / profile.rimR * rimWidth * rect.width / 2
    let ry = rx * tilt
    let x = rect.minX + (rim.x + inkOffset.x) * rect.width
    let y = rect.minY + (lerp(floorY, surfaceY, fraction) + inkOffset.y) * rect.height
    return CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry)
  }

  public init?(_ request: PlateRequest) {
    guard request.style == .riso, case .glass = request.layout,
      request.ground.isClear, !request.ground.texture
    else { return nil }
    let model = DrinkModel(request.spec, style: .riso)
    let drawing = risoDrawing(
      model, id: "cp", layout: request.layout, ground: request.ground, separateGarnish: true)
    let scene = drawing.scene
    let renderer = SceneRenderer(scene, width: request.pixelWidth, height: request.pixelHeight)
    let nodes = scene.nodes
    guard let front = scene.glassStart,
      let glass = renderer.render(
        nodes: [nodes[0]] + nodes[front..<drawing.garnishStart], opaque: false),
      let liquid = renderer.render(nodes: nodes[1..<drawing.iceStart], opaque: false)
    else { return nil }
    self.glass = glass
    iceChips = RisoIceChip.mound(model)
    halfRim = request.spec.appearance?.halfRim == true
    if model.salt {
      let bare = risoDrawing(
        model, id: "cp", layout: request.layout, ground: request.ground,
        separateGarnish: true, bareRim: true)
      guard let start = bare.scene.glassStart else { return nil }
      bareGlass = renderer.render(
        nodes: [nodes[0]] + bare.scene.nodes[start..<bare.garnishStart], opaque: false)
    } else {
      bareGlass = nil
    }
    self.liquid = liquid
    color = drawing.liquidInk
    ice =
      drawing.iceStart == front
      ? nil : renderer.render(nodes: nodes[drawing.iceStart..<front], opaque: false)
    garnish =
      model.prims.isEmpty
      ? nil : renderer.render(nodes: nodes[drawing.garnishStart..<drawing.capStart], opaque: false)
    foamCap =
      drawing.capStart == drawing.marksStart
      ? nil : renderer.render(nodes: nodes[drawing.capStart..<drawing.marksStart], opaque: false)
    let v = drawing.view, g = model.glass, box = scene.viewBox
    let order = drawing.cubes.indices.sorted { drawing.cubes[$0].0.c.y < drawing.cubes[$1].0.c.y }
    let loose: [RisoIceCube] = drawing.cubes.enumerated().compactMap { index, item in
      guard case .cube(let center, let size, let rotation) = item.0,
        let rank = order.firstIndex(of: index)
      else { return nil }
      return RisoIceCube(
        center: center, size: size, rotation: rotation, rank: rank,
        view: v, box: box, pixels: request.pixelWidth, nodes: item.1, key: drawing.key)
    }
    cubes = RisoIceCube.stack(loose, in: g, view: v, box: box)
    packedIce = model.crushed != nil
    let wall = g.innerBetween(g.floorY, g.rimY, inset: 0).filter { $0.x > 0 }
    let right = wall.reversed().map { v.p(V3($0.x, $0.y, 0)) }
    let left = wall.map { v.p(V3(-$0.x, $0.y, 0)) }
    let base = v.ring(g.rAt(g.floorY), g.floorY, 0, .pi, 32)
    iceChannel = (right + base + left).map {
      CGPoint(x: ($0.x - box.minX) / box.width, y: ($0.y - box.minY) / box.height)
    }
    foamDots = drawing.foamDots.map {
      CGRect(
        x: ($0.minX - box.minX) / box.width, y: ($0.minY - box.minY) / box.height,
        width: $0.width / box.width, height: $0.height / box.height)
    }
    func y(_ h: Double) -> CGFloat { (v.p(V3(0, h, 0)).y - box.minY) / box.height }
    rim = CGPoint(x: (v.cx - box.minX) / box.width, y: y(g.rimY))
    rimWidth = 2 * g.rimR * v.s / box.width
    backRimY = rim.y - (g.rimR + g.t) * v.s * tilt / box.height
    floorY = y(g.floorY)
    profile = g
    fullHeight = model.foam?.y1 ?? model.fillY
    surfaceY = y(fullHeight)
    inkOffset = CGPoint(x: drawing.liquidShift.x / box.width, y: drawing.liquidShift.y / box.height)
  }
}

/// Resting places measured from the center of the rim, in rim diameters.
/// Fill the lower rows first so new arrivals always have support.
public struct RisoIceChip: Sendable {
  public let center: CGPoint
  public let radius: Double
  public let angle: Double
  public let rounded: Bool

  static func mound(_ model: DrinkModel) -> [Self] {
    guard model.isNative, let ice = model.spec.appearance?.extraIce else { return [] }
    let rounded = ice == .pebble
    let rows = rounded ? 4 : 7
    let radius = rounded ? 0.063 : 0.032
    var random = SeededRandom(seed: plateHash(model.spec.seedName + "topUp"))
    var chips: [Self] = []
    for row in 0..<rows {
      let height = Double(row) / Double(rows - 1)
      let width = 0.43 * sqrt(1 - height * 0.91)
      let count = Int(width / radius) + 2
      var layer: [Self] = []
      for column in 0..<count {
        let x = width * (Double(column) * 2 / Double(count - 1) - 1)
        let y = 0.027 - height * 0.19 + (random.next() - 0.5) * radius
        let r = radius * (0.7 + random.next() * 0.4)
        layer.append(
          Self(center: CGPoint(x: x, y: y), radius: r, angle: random.next() * tau, rounded: rounded)
        )
      }
      while !layer.isEmpty {
        chips.append(layer.remove(at: Int(random.next() * Double(layer.count))))
      }
    }
    return chips
  }

  func nodes(at c: P2, radius r: Double, angle: Double) -> [PlateNode] {
    var shape = PathData()
    if rounded {
      shape.addEllipse(c, r, r * 0.87)
    } else {
      let a = P2(cos(angle), sin(angle)) * r, b = P2(-a.y, a.x)
      shape.add(
        [c - a - b * 0.6, c + a * 0.4 - b, c + a + b * 0.45, c - a * 0.28 + b], closed: true)
    }
    let frost = PlateColor("#e6f4ff")
    return [
      .path(
        shape,
        paint(
          fill: .color(PlateColor("#accadb")), fillOpacity: 0.53, stroke: frost, width: r * 0.13,
          strokeOpacity: 0.81)),
      .ellipse(
        c - P2(0.27, 0.3) * r, rx: r * 0.39, ry: r * 0.2, rotation: nil,
        paint(fill: .color(frost), fillOpacity: 0.87)),
    ]
  }
}
