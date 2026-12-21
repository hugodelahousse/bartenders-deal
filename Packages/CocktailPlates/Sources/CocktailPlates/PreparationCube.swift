import CoreGraphics

/// A loose cube uses the same bevels, camera and resting orientation as its
/// counterpart on the plate. Turn it in three dimensions while it's falling.
public struct PreparationCube: Sendable {
  public struct Face: Sendable {
    public let points: [CGPoint]
    public let shadow: Bool
    public let opacity: Double
    public let bevel: Bool
  }

  public let key: PlateColor
  public let rank: Int
  public let center: CGPoint
  public private(set) var dryCenter: CGPoint = .zero
  /// Side of the square enclosing every orientation, as a fraction of plate width.
  public let span: CGFloat
  public let submerged: CGImage?
  private let size: V3
  private let rotation: V3
  private let resting: [Face]

  init(
    center: V3, size: V3, rotation: V3, rank: Int, view: PlateView, box: CGRect,
    pixels: Int, nodes: [PlateNode], key: PlateColor
  ) {
    self.key = key
    self.rank = rank
    let p = view.p(center)
    self.center = CGPoint(x: (p.x - box.minX) / box.width, y: (p.y - box.minY) / box.height)
    let side = hypot3(size) * 1.04
    span = side * view.s / box.width
    self.size = size / side
    self.rotation = rotation
    resting = Self.project(size / side, rotation)
    // Preserve the exact liquid tint, including opaque drinks that hide the cube.
    let width = side * view.s
    let crop = CGRect(x: p.x - width / 2, y: p.y - width / 2, width: width, height: width)
    let scene = PlateScene(viewBox: crop, nodes: nodes, isClear: true)
    let resolution = max(1, Int(ceil(span * Double(pixels))))
    submerged =
      nodes.isEmpty ? nil : SceneRenderer(scene, width: resolution, height: resolution).render()
  }

  /// Pack the projected bevels from the bottom up. A small overlap gives
  /// neighboring cubes room to sit in front of one another in the bowl.
  static func stack(_ pieces: [Self], in glass: GlassGeometry, view: PlateView, box: CGRect)
    -> [Self]
  {
    guard !pieces.isEmpty else { return [] }
    let radius = glass.rimR * view.s
    let pitch = radius / 48
    var heights = (-48...48).map { column in
      let x = abs(Double(column)) * pitch / view.s
      var y = glass.floorY
      while y < glass.rimY && glass.rAt(y) < x { y += pitch / view.s }
      return view.p(V3(0, y, 0)).y
    }
    var result = pieces
    for i in pieces.indices.sorted(by: { pieces[$0].rank < pieces[$1].rank }) {
      let cube = pieces[i]
      let scale = cube.span * box.width
      var profile = [Int: (top: Double, bottom: Double)]()
      for face in cube.resting {
        for (a, b) in zip(face.points, face.points.dropFirst() + face.points.prefix(1)) {
          let n = max(1, Int(ceil(abs(a.x - b.x) * scale / pitch)))
          for k in 0...n {
            let t = Double(k) / Double(n)
            let x = Int((lerp(a.x, b.x, t) * scale / pitch).rounded())
            let y = lerp(a.y, b.y, t) * scale
            let edge = profile[x] ?? (y, y)
            profile[x] = (min(edge.0, y), max(edge.1, y))
          }
        }
      }
      let preferred = box.minX + cube.center.x * box.width - view.cx
      var best = -Double.infinity
      var column = 0
      var landing = 0.0
      for offset in -48...48 {
        var y = Double.infinity
        for (dx, edge) in profile {
          let index = 48 + offset + dx
          guard heights.indices.contains(index) else { y = -.infinity; break }
          y = min(y, heights[index] - edge.bottom)
        }
        let score = y - abs(Double(offset) * pitch - preferred) * 0.32
        if score > best {
          best = score
          column = offset
          landing = y
        }
      }
      guard best.isFinite else { result[i].dryCenter = cube.center; continue }
      for (dx, edge) in profile {
        let index = 48 + column + dx
        heights[index] = min(heights[index], landing + edge.top + scale * 0.09)
      }
      result[i].dryCenter = CGPoint(
        x: (view.cx + Double(column) * pitch - box.minX) / box.width,
        y: (landing - box.minY) / box.height)
    }
    return result
  }

  public func faces(turn: Double) -> [Face] {
    if turn == 0 { return resting }
    let axis = V3(0.64, rank.isMultiple(of: 2) ? 0.57 : -0.57, 0.83)
    return Self.project(size, rotation + axis * turn)
  }

  private static func project(_ size: V3, _ rotation: V3) -> [Face] {
    let bevel = min(size.x, size.y, size.z) * 0.112
    return iceFacets(center: .zero, size: size, rotation: rotation, bevel: bevel).map { face in
      let light = clamp(dot(face.n, lightDir), 0, 1)
      return Face(
        points: face.pts.map { CGPoint(x: $0.x, y: -$0.y * cosTilt + $0.z * tilt) },
        shadow: light < 0.1,
        opacity: exposedIceOpacity(light: light, edge: face.edge, top: face.n.y > 0.92),
        bevel: face.edge)
    }
  }
}
