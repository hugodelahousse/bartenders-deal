import Foundation
import RecipeKit

/// Cut the twelve edges off a box. The wide faces are flat, the bevels carry most of
/// the reflection, and three bevels meet in a small triangle at each corner.
func iceFacets(center: V3, size: V3, rotation: V3, bevel: Double) -> [(
  pts: [V3], n: V3, edge: Bool
)] {
  let r = euler(rotation)
  let inner = size - V3(repeating: 2 * bevel)
  var facets = boxFaces(c: center, size: inner, rot: rotation).map { face in
    (pts: face.pts.map { $0 + face.n * bevel }, n: face.n, edge: false)
  }
  let axes = [V3(1, 0, 0), V3(0, 1, 0), V3(0, 0, 1)].map { mv(r, $0) }
  for i in 0..<3 {
    let j = (i + 1) % 3, k = (i + 2) % 3
    let half = axes[i] * (inner[i] / 2)
    for a in [-1.0, 1] {
      for b in [-1.0, 1] {
        let u = axes[j] * a, w = axes[k] * b
        let mid = center + u * (inner[j] / 2) + w * (inner[k] / 2)
        let n = norm(u + w)
        if dot(n, viewDir) > 0.02 {
          let x = mid + u * bevel, y = mid + w * bevel
          facets.append(([x - half, x + half, y + half, y - half], n, true))
        }
        if i == 0 {
          for sign in [-1.0, 1] {
            let z = axes[i] * sign, corner = mid + half * sign
            let normal = norm(u + w + z)
            if dot(normal, viewDir) > 0.02 {
              facets.append(([u, w, z].map { corner + $0 * bevel }, normal, true))
            }
          }
        }
      }
    }
  }
  return facets
}

/// Light from the same source hits the same bevels during a drop and at rest.
func exposedIceOpacity(light: Double, edge: Bool, top: Bool) -> Double {
  edge ? 0.15 + pow(light, 3) * 0.41 : top ? 0.29 : 0.15 + 0.17 * light
}

/// Separate the exposed crown from the part seen through the drink. Submerged
/// ice gets a single translucent wash, so overlaps still show the liquid below.
func iceCube(
  _ m: DrinkModel, _ v: PlateView, center: V3, size: V3, rotation: V3,
  key: PlateColor, paper: PlateColor, dark: Bool, engraved: Bool = false
) -> [PlateNode] {
  if m.opaque && center.y + hypot3(size) / 2 < m.fillY { return [] }
  let ceiling = m.opaqueFloatY ?? m.fillY
  let block = m.spec.ice == .block
  let bevel = min(size.x, size.y, size.z) * (block ? 0.042 : 0.112)
  let liquid = m.colorAt(center.y)
  let depth = clamp((center.y - m.glass.floorY) / max(0.001, m.fillY - m.glass.floorY), 0, 1)
  let transmission = (1 - m.opacity).squareRoot() * (block ? 1 : 0.62 + 0.62 * depth)
  var nodes: [PlateNode] = []
  var cuts = PathData(), hatching = PathData()
  for (pts, n, edge) in iceFacets(center: center, size: size, rotation: rotation, bevel: bevel) {
    let lit = clamp(dot(n, lightDir), 0, 1)
    let glint = pow(lit, 3)
    let top = n.y > 0.92
    func facet(_ points: [V3], ink: PlateColor, opacity: Double) {
      if points.count < 3 { return }
      nodes.append(
        .path(
          PathData(points.map(v.p), closed: true),
          paint(fill: .color(ink), fillOpacity: opacity)))
    }
    if !m.opaque {
      let face = dark ? 0.067 + lit * 0.17 : 0.11 + lit * 0.25
      let highlight = 0.16 + glint * 0.35
      let ink = lit < 0.1 ? key.mix(liquid, 0.25) : paper
      facet(
        clipBelow(pts, ceiling), ink: ink,
        opacity: (edge ? highlight : face) * (block ? 1 : 1.08) * transmission)
    }
    if !edge, !m.opaque, n.y < 0.9 {
      // The larger block carries a second reflection just inside the cut edge.
      let a = pts[0], b = pts[1], c = pts[2], d = pts[3]
      func at(_ x: Double, _ y: Double) -> V3 {
        lerp3(lerp3(a, b, x), lerp3(d, c, x), y)
      }
      let sliver = [at(0.08, 0.07), at(0.78, 0.07), at(0.26, 0.12), at(0.09, 0.35)]
      facet(clipBelow(sliver, ceiling), ink: paper, opacity: (block ? 0.16 : 0.14) * transmission)
      if block {
        let facetCut = [at(0.09, 0.68), at(0.44, 0.88), at(0.97, 0.95), at(0.03, 0.97)]
        facet(clipBelow(facetCut, ceiling), ink: paper, opacity: 0.12 * transmission)
        var trapped = PathData()
        var random = SeededRandom(seed: plateHash(m.spec.seedName + (n.x < 0 ? "L" : "R")))
        for _ in 0..<16 {
          let x = 0.11 + random.next() * 0.56
          let y = 0.63 + 0.23 * random.next() - 0.31 * x
          let bubble = at(x, y)
          if bubble.y < ceiling { trapped.addDot(v.p(bubble)) }
        }
        nodes.append(
          .path(
            trapped,
            paint(
              fill: .empty, stroke: paper, width: 0.84, strokeOpacity: 0.58 * transmission,
              roundCap: true)))
      }
    }
    if engraved && !edge {
      // Broken contours let the colour of the drink through. On the shaded
      // side, short parallel cuts follow the plane of the ice.
      let visible = m.opaque ? clipAbove(pts, m.fillY) : clipBelow(pts, ceiling)
      if visible.count > 2 { cuts.add(visible.map(v.p), closed: true) }
      if !m.opaque && lit < 0.6 {
        let lines = block ? 17 : 7
        for i in 1...lines {
          let t = Double(i) / Double(lines + 1)
          let a = lerp3(pts[0], pts[3], t), b = lerp3(pts[1], pts[2], t)
          let end = lerp3(a, b, 0.12 + 0.42 * pow(1 - t, 2))
          if a.y <= ceiling && end.y <= ceiling { hatching.add([v.p(a), v.p(end)]) }
        }
      }
    }
    let crown = exposedIceOpacity(light: lit, edge: edge, top: top)
    facet(clipAbove(pts, m.fillY), ink: lit < 0.1 ? key : paper, opacity: crown)
  }
  if engraved {
    // Light ink disappears against a pale, cloudy drink on dark paper.
    let pale = dark && m.gradient != nil && liquid.r > 175 && liquid.g > 190
    let line = pale ? liquid.mix(PlateColor("#20251b"), 0.62) : key
    nodes.append(
      .path(
        cuts,
        paint(
          fill: .empty, stroke: line, width: 0.52,
          strokeOpacity: m.opaque ? 0.38 : 0.52 * transmission, roundJoin: true)))
    nodes.append(
      .path(
        hatching,
        paint(
          fill: .empty, stroke: line, width: 0.34,
          strokeOpacity: 0.52 * transmission, roundCap: true)))
  }
  return nodes
}

/// On an ice ball only the exposed cap and narrow arcs of reflection catch the light.
func iceSphere(
  _ m: DrinkModel, _ v: PlateView, center: V3, radius: Double, key: PlateColor, paper: PlateColor
) -> [PlateNode] {
  let c = v.p(center), r = radius * v.s
  func arc(_ start: Double, _ end: Double, _ scale: Double) -> [P2] {
    (0...32).map { i in
      let angle = lerp(start, end, Double(i) / 32)
      return c + P2(sin(angle), -cos(angle)) * (r * scale)
    }
  }
  let angle = acos(clamp((m.fillY - center.y) * cosTilt / radius, -1, 1))
  var nodes: [PlateNode] = []
  if !m.opaque {
    let transmission = 1 - m.opacity
    nodes.append(
      .circle(
        c, r,
        paint(
          fill: .color(paper), fillOpacity: 0.09 * transmission,
          stroke: key, width: 0.65, strokeOpacity: 0.48 * transmission)))
    let rim = arc(1.42, 3.19, 0.98) + arc(3.19, 1.42, 0.94)
    nodes.append(
      .path(
        PathData(rim, closed: true), paint(fill: .color(paper), fillOpacity: 0.24 * transmission)))
  }
  let cap = arc(-angle, angle, 1)
  nodes.append(.path(PathData(cap, closed: true), paint(fill: .color(paper), fillOpacity: 0.31)))
  let glint = arc(-angle * 0.89, angle * 0.12, 0.93) + arc(angle * 0.12, -angle * 0.89, 0.89)
  nodes.append(.path(PathData(glint, closed: true), paint(fill: .color(paper), fillOpacity: 0.48)))
  return nodes
}

/// Crushed ice packs up the wall and spills above the rim. Scatter the highlights
/// across both regions together so there is no separate ellipse of exposed liquid.
func packedIce(
  _ m: DrinkModel, _ v: PlateView, key: PlateColor, paper: PlateColor, dark: Bool,
  engraved: Bool = false
) -> [PlateNode] {
  guard let bed = m.crushed else { return [] }
  let g = m.glass
  var random = SeededRandom(seed: plateHash(m.spec.seedName + "crush"))
  let pebbles = !engraved && m.spec.appearance?.extraIce == .pebble
  let step = pebbles ? bed.rt * 0.19 : min(0.035, bed.rt * 0.155)
  // Translucent drinks show the pack deep in the glass. In creamy drinks
  // the glints disappear as soon as the chips go under the surface.
  let reach =
    m.opaque ? max(step, bed.top - m.fillY + step) : bed.rt * (1.22 - 0.87 * pow(m.opacity, 3))
  let phase = random.next() * tau
  func ridge(_ u: Double) -> Double {
    let slope = max(0, 1 - u * u)
    let peak = 0.8 + 0.18 * sin(6 * u + phase) + 0.075 * cos(15 * u - phase)
    return bed.top + bed.h * slope * peak
  }
  let crest = (0...48).map { k -> P2 in
    let u = Double(k) / 24 - 1
    return v.p(V3(u * bed.rt, ridge(u) - step * random.next() * 0.65, 0))
  }
  let tint = m.colorAt(m.fillY).mix(paper, 0.68)
  var result: [PlateNode] = []
  let inner = g.innerBetween(min(m.fillY, bed.top), bed.top, inset: 0).filter { $0.x > 0 }
  let right = inner.reversed().map { v.p(V3($0.x, $0.y, 0)) }
  let left = inner.map { v.p(V3(-$0.x, $0.y, 0)) }
  let base = v.ring(g.rAt(m.fillY), m.fillY, 0, .pi, 48)
  let ice = crest + right + base + left
  result.append(
    .path(PathData(ice, closed: true), paint(fill: .color(tint), fillOpacity: dark ? 0.59 : 0.66)))

  // Batch the little facets by ink density. A dark pocket, a broad translucent
  // plane, and an occasional glint give each piece a different silhouette.
  let tones: [(PlateColor, Double)] = [
    (key.mix(PlateColor("#191929"), 0.70), 0.18), (paper, 0.08), (paper, 0.14),
    (paper, 0.24), (paper, 0.32), (paper, 0.56), (paper, 0.98),
  ]
  var chips = PathData()
  var paths = Array(repeating: PathData(), count: tones.count)
  let highlight = tones.count - 1
  var y = bed.top + bed.h
  while y > g.floorY + step && (!m.opaque || y > m.fillY - step) {
    let r = g.rAt(min(y, bed.top))
    var x = -r + step * random.next()
    while x < r {
      let u = x / r
      let size = step * lerp(pebbles ? 0.62 : 0.31, 1.02, pow(random.next(), 1.36))
      let cy = y + step * (random.next() - 0.5)
      x += step * lerp(0.53, 1.22, random.next())
      guard abs(u) * r + size < r, cy < ridge(u) else { continue }
      let depth = max(0, bed.top - cy)
      let wet = clamp(1 - depth / reach + 0.09 * sin(u * 9), 0, 1)
      if wet < 0.1 && (m.opacity > 0.65 || random.next() < 0.63) { continue }
      let z = r * sqrt(1 - u * u) * clamp((ridge(u) - cy) / bed.h, 0, 1)
      let c = v.p(V3(r * u, cy, z))
      let angle = random.next() * tau
      let rx = v.s * size, ry = rx * lerp(pebbles ? 0.82 : 0.47, 1.02, random.next())
      let side = P2(cos(angle), sin(angle)) * rx, up = P2(-sin(angle), cos(angle)) * ry
      var stone: [P2] = []
      stone.reserveCapacity(7)
      for j in 0..<7 {
        let a = (Double(j) + random.next() * 0.54) * (tau / 7)
        stone.append(c + (side * cos(a) + up * sin(a)) * lerp(0.73, 1.08, random.next()))
      }
      let lit = random.next()
      let tone = lit < 0.21 ? 0 : 1 + Int(4.2 * wet * lit)
      if pebbles {
        paths[tone].addEllipse(c, rx, ry)
      } else {
        paths[tone].add(stone, closed: true)
      }
      if engraved && wet > 0.18 && lit > 0.24 {
        chips.add([stone[5], stone[6], stone[0]])
        if lit > 0.68 {
          chips.add([stone[5] * 0.68 + c * 0.32, stone[6] * 0.68 + c * 0.32])
        }
      }
      let edge = [stone[0], stone[1], stone[2], (stone[1] + c) * 0.5]
      paths[lit > 0.63 ? 0 : min(highlight, tone + 1)].add(edge, closed: true)
      if random.next() < 0.52 * wet {
        paths[highlight].add([stone[3], stone[4], stone[4] * 0.68 + c * 0.32], closed: true)
        let drop = lerp(0.0008, 0.0028, random.next()) * v.s
        paths[highlight].addEllipse(stone[2], drop, drop)
      }
    }
    y -= step * (y < bed.top - bed.rt ? 1.54 : 0.63)
  }
  for (path, ink) in zip(paths, tones) {
    result.append(.path(path, paint(fill: .color(ink.0), fillOpacity: ink.1)))
  }
  if engraved {
    result.append(
      .path(
        chips,
        paint(
          fill: .empty, stroke: key, width: 0.4,
          strokeOpacity: dark ? 0.65 : 0.41, roundJoin: true)))
  }
  return result
}
