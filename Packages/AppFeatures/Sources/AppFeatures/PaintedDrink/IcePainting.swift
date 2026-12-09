import SwiftUI

/// Ice as painted sprites that sit in the liquid: cubes, one big rock, cracked chunks, or a
/// crushed mound. Above the liquid line it's pale and crisp; below, the drink stains it and its
/// edges go soft.
enum IcePainting {
  typealias V = (CGFloat, CGFloat, CGFloat)

  struct Cube {
    var x: CGFloat
    var z: CGFloat
    /// Height of the center above the liquid line.
    var y: CGFloat
    var size: CGFloat
    var turn: Double
    var tip: Double
    /// Squash for cracked, irregular chunks.
    var stretch: CGFloat = 1
  }

  static func paint(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    switch s.base.ice {
    case .none: return
    case .crushed: crushed(p, s, &rng)
    case .bigCube, .cubes, .cracked:
      for cube in cubes(s).sorted(by: { $0.z < $1.z }) { paintCube(p, s, cube, &rng) }
    }
  }

  /// Where the pieces sit, from the glass's inside width at the liquid line.
  static func cubes(_ s: DrinkStage) -> [Cube] {
    var rng = PaintRNG(seed: s.seed, salt: 99)
    let inner = s.liquidRX * 2
    let depth = s.liquidDepth
    guard inner > 8, depth > 4 else { return [] }
    switch s.base.ice {
    case .bigCube:
      let size = min(inner * 0.6, depth * 0.95)
      return [
        Cube(x: -inner * 0.04, z: -inner * 0.03, y: -size * 0.18, size: size, turn: 0.42, tip: 0.06)
      ]
    case .cubes, .cracked:
      let cracked = s.base.ice == .cracked
      let tall = depth > inner * 1.3
      var size = min(inner * (tall ? 0.62 : 0.4), depth * 0.6)
      if cracked { size *= 0.8 }
      var out: [Cube] = []
      if tall {
        // A column of cubes in a tall glass, the top one breaking the surface.
        var y = -size * 0.2
        var i = 0
        while -y < depth - size * 0.4, i < 5 {
          out.append(
            Cube(
              x: CGFloat(rng.signed()) * inner * 0.1,
              z: (i.isMultiple(of: 2) ? 1 : -1) * inner * 0.06,
              y: y, size: size * CGFloat(rng.range(0.9...1.05)), turn: rng.range(0.2...1.3),
              tip: rng.signed() * (cracked ? 0.35 : 0.15),
              stretch: cracked ? CGFloat(rng.range(0.7...1.2)) : 1))
          y -= size * 0.92
          i += 1
        }
      } else {
        // Two or three, staggered in depth: one riding high at the back, others lower in front.
        let count = cracked ? 4 : (inner > size * 2.2 ? 3 : 2)
        let slots: [(CGFloat, CGFloat, CGFloat)] = [
          (0.12, -0.14, -0.12), (-0.16, 0.12, -0.3), (0.2, 0.14, -0.62), (-0.08, -0.1, -0.85),
        ]
        for i in 0..<count {
          let slot = slots[i]
          out.append(
            Cube(
              x: inner * slot.0, z: inner * slot.1, y: size * slot.2,
              size: size * CGFloat(rng.range(0.88...1.05)),
              turn: 0.35 + Double(i) * 0.6 + rng.signed() * 0.15,
              tip: rng.signed() * (cracked ? 0.35 : 0.12),
              stretch: cracked ? CGFloat(rng.range(0.7...1.25)) : 1))
        }
      }
      return out
    default: return []
    }
  }

  static func paintCube(_ p: Painter, _ s: DrinkStage, _ cube: Cube, _ rng: inout PaintRNG) {
    let t = LiquidPainting.tones(s)
    let h = cube.size / 2
    func corner(_ dx: CGFloat, _ dy: CGFloat, _ dz: CGFloat) -> V {
      let ct = CGFloat(cos(cube.turn))
      let st = CGFloat(sin(cube.turn))
      let ctip = CGFloat(cos(cube.tip))
      let stip = CGFloat(sin(cube.tip))
      let x1 = (dx * ctip - dy * stip) * cube.stretch
      let y1 = dx * stip + dy * ctip
      return (cube.x + x1 * ct + dz * st, cube.y + y1, cube.z - x1 * st + dz * ct)
    }
    let top: [V] = [corner(-h, h, -h), corner(h, h, -h), corner(h, h, h), corner(-h, h, h)]
    let left: [V] = [corner(-h, h, h), corner(h, h, h), corner(h, -h, h), corner(-h, -h, h)]
    let right: [V] = [corner(h, h, h), corner(h, h, -h), corner(h, -h, -h), corner(h, -h, h)]
    let faces: [(poly: [V], light: Double)] = [(right, 0.2), (left, 0.55), (top, 0.85)]

    for face in faces {
      for submerged in [true, false] {
        let poly = clipToLiquid(face.poly, keepBelow: submerged)
        guard poly.count > 2 else { continue }
        var path = Path()
        path.addLines(poly.map { s.project($0.0, $0.1, $0.2) })
        path.closeSubpath()
        if submerged {
          // Under the liquid: a lighter, quieter patch of the drink. Two tones, a few long
          // strokes, no crisp facets; the shape still reads.
          var c = p.context
          c.opacity = 0.3 + 0.25 * face.light
          c.fill(path, with: .color(t.lit.mixed(Ink.ivory, 0.15).color))
          var faceRNG = rng
          Painter(context: p.context, stamps: p.stamps).fill(
            path, spacing: cube.size * 0.16, length: cube.size * 0.7, width: cube.size * 0.22,
            angle: .pi / 2 - 0.2, angleJitter: 0.1, stamps: [2, 5], clip: false, rng: &faceRNG
          ) { pt, rng in
            guard path.contains(pt) else { return nil }
            let tone = band(face.light, [0.5], wobble: 0.15, rng: &rng)
            return ([t.body.mixed(t.glow, 0.5), t.lit.mixed(Ink.ivory, 0.2)][tone], 0.4)
          }
          rng = faceRNG
          // A soft lit edge where the face turns toward the lamp.
          let pts = poly.map { s.project($0.0, $0.1, $0.2) }
          if face.light > 0.5, pts.count > 2 {
            p.stroke(
              pts[0], pts[pts.count - 1], width: max(1, cube.size * 0.05),
              color: t.lit.mixed(Ink.ivory, 0.3), opacity: 0.45, stamp: 5)
          }
        } else {
          // Clear ice: the drink and the dark show through; light lives in the edges.
          let tones = [
            t.body.mixed(Ink.blueGray, 0.5), t.glow.mixed(Ink.ivory, 0.45),
            Ink.ivory.mixed(t.glow, 0.15),
          ]
          var c = p.context
          c.fill(path, with: .color(tones[0].opacity(0.35).color))
          // Each face a soft sheet of light, brightest toward the lamp, then a couple of long
          // glassy streaks; no stroke texture, so it stays clear.
          let box = path.boundingRect
          let lit = tones[face.light > 0.8 ? 2 : face.light > 0.5 ? 1 : 0]
          c.fill(
            path,
            with: .linearGradient(
              Gradient(colors: [
                lit.opacity(0.25 + 0.35 * face.light).color, lit.opacity(0.08).color,
              ]), startPoint: CGPoint(x: box.minX, y: box.minY),
              endPoint: CGPoint(x: box.maxX, y: box.maxY)))
          var faceRNG = rng
          if face.light > 0.5 {
            let a = CGPoint(x: box.minX + box.width * 0.25, y: box.minY + box.height * 0.2)
            let b = CGPoint(x: box.minX + box.width * 0.6, y: box.maxY - box.height * 0.2)
            Painter(context: c, stamps: p.stamps).stroke(
              a, b, width: max(1, cube.size * 0.06), color: Ink.ivory,
              opacity: 0.35 * faceRNG.range(0.6...1), stamp: 2)
          }
          rng = faceRNG
        }
      }
    }
    // Found edges: the lit top edges of the cube, where they're above the drink.
    let edges: [(V, V)] = [(top[3], top[0]), (top[0], top[1]), (top[3], top[2])]
    for (a, b) in edges where a.1 > 0 && b.1 > 0 {
      p.stroke(
        s.project(a.0, a.1, a.2), s.project(b.0, b.1, b.2), width: max(1, cube.size * 0.035),
        color: Ink.tungsten.mixed(Ink.ivory, 0.5), opacity: 0.85, stamp: 2)
    }
  }

  /// Clips a 3D polygon against the liquid plane (y = 0), keeping the part below or above it.
  static func clipToLiquid(_ poly: [V], keepBelow: Bool) -> [V] {
    func inside(_ v: V) -> Bool { keepBelow ? v.1 <= 0 : v.1 >= 0 }
    var out: [V] = []
    for i in poly.indices {
      let a = poly[i]
      let b = poly[(i + 1) % poly.count]
      if inside(a) { out.append(a) }
      if inside(a) != inside(b) {
        let k = a.1 / (a.1 - b.1)
        out.append((a.0 + (b.0 - a.0) * k, 0, a.2 + (b.2 - a.2) * k))
      }
    }
    return out
  }

  /// Crushed or pebble ice: the drink packed with small pale chips, heaped above the rim.
  static func crushed(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let t = LiquidPainting.tones(s)
    let rx = s.half(0) - s.wall
    let heap = min(s.h * 0.16, rx * 0.5)
    let rimY = s.y(0)
    // The mound: the rim ellipse's far half pushed up into a dome.
    var mound = Path()
    let steps = 40
    for i in 0...steps {
      let a = Double.pi + Double.pi * Double(i) / Double(steps)
      let u = cos(a)
      let lift = heap * CGFloat(sqrt(max(0, 1 - u * u)))
      let pt = CGPoint(x: s.cx + rx * CGFloat(u), y: rimY + rx * s.k * CGFloat(sin(a)) - lift)
      if i == 0 { mound.move(to: pt) } else { mound.addLine(to: pt) }
    }
    mound.addLines(s.arc(0, inset: s.wall, from: 0, to: .pi, steps: 20))
    mound.closeSubpath()
    let chip = max(2.5, rx * 0.2)
    let above = [Ink.ivory.mixed(Ink.blueGray, 0.5), Ink.ivory.mixed(Ink.tungsten, 0.4), Ink.ivory]
    let below = [
      t.deep.mixed(t.body, 0.5), t.body.mixed(Ink.ivory, 0.2), t.glow.mixed(Ink.ivory, 0.35),
    ]
    // Chips in the drink, then the heap on top.
    if !s.vessel.isOpaque, t.density < 0.75 {
      p.fill(
        s.liquid(), spacing: chip * 1.1, length: chip * 1.5, width: chip, angle: 0.4,
        angleJitter: 0.6, stamps: [2, 5], rng: &rng
      ) { pt, rng in
        guard rng.unit() < 0.4 else { return nil }
        let light = s.cylinderLight(x: pt.x, at: (pt.y - s.top) / s.h)
        let tone = band(light, [0.3, 0.65], wobble: 0.15, rng: &rng)
        return (below[tone], 0.4)
      }
    }
    p.context.fill(mound, with: .color(above[0].scaled(0.8).color))
    p.fill(
      mound, spacing: chip * 0.75, length: chip * 1.6, width: chip * 1.1, angle: 0.25,
      angleJitter: 0.5,
      stamps: [2, 0, 5], rng: &rng
    ) { pt, rng in
      let u = Double((pt.x - s.cx) / rx)
      let v = Double((pt.y - (rimY - heap)) / max(1, heap + rx * s.k))
      let light = 0.75 - 0.45 * u - 0.3 * v
      let tone = band(light, [0.3, 0.65], wobble: 0.06, rng: &rng)
      return (above[tone], 0.95)
    }
  }
}
