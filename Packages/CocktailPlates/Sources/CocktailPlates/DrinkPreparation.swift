import CoreGraphics

/// The moving parts of a glass-only print, all registered to the full image.
/// Coordinates are fractions of its width and height, measured from the top left.
public struct DrinkPreparation: Sendable {
  public let style: PlateArtStyle
  public let back: CGImage?
  public let glass: CGImage
  public let bareGlass: CGImage?
  public let foamCap: CGImage?
  public let foamDots: [CGRect]
  public let halfRim: Bool
  public let iceChips: [PreparationChip]
  public let liquid: CGImage
  public let color: PlateColor
  public let ice: CGImage?
  /// Back to front, independently of the order in which they fall.
  public let cubes: [PreparationCube]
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
    guard case .glass = request.layout, request.ground.isClear, !request.ground.texture else {
      return nil
    }
    style = request.style
    let model = DrinkModel(request.spec, style: request.style)
    func layers(bare: Bool = false) -> PreparationDrawing {
      let draw = request.style == .riso ? risoDrawing : engravedDrawing
      return draw(model, "cp", request.layout, request.ground, true, bare)
    }
    let drawing = layers()
    let scene = drawing.scene
    let renderer = SceneRenderer(scene, width: request.pixelWidth, height: request.pixelHeight)
    let nodes = scene.nodes
    let frontStart = request.style == .riso ? 0 : drawing.liquidStart
    back = frontStart == 0 ? nil : renderer.render(nodes: nodes[..<frontStart], opaque: false)
    guard let front = scene.glassStart,
      let glass = renderer.render(
        nodes: nodes[frontStart..<drawing.liquidStart] + nodes[front..<drawing.garnishStart],
        opaque: false),
      let liquid = renderer.render(
        nodes: nodes[drawing.liquidStart..<drawing.iceStart], opaque: false)
    else { return nil }
    self.glass = glass
    iceChips = PreparationChip.mound(model)
    halfRim = request.spec.appearance?.halfRim == true
    if model.salt {
      let bare = layers(bare: true)
      guard let start = bare.scene.glassStart else { return nil }
      bareGlass = renderer.render(
        nodes: nodes[frontStart..<drawing.liquidStart]
          + bare.scene.nodes[start..<bare.garnishStart], opaque: false)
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
    let loose: [PreparationCube] = drawing.cubes.enumerated().compactMap { index, item in
      guard case .cube(let center, let size, let rotation) = item.0,
        let rank = order.firstIndex(of: index)
      else { return nil }
      return PreparationCube(
        center: center, size: size, rotation: rotation, rank: rank,
        view: v, box: box, pixels: request.pixelWidth, nodes: item.1, key: drawing.key)
    }
    cubes = PreparationCube.stack(loose, in: g, view: v, box: box)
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
