import CocktailPlates
import SwiftUI

/// Release the lowest pieces first. Shorter flights to the upper layers
/// start later so a cube never arrives before its support.
struct CubeDrop {
  let center: CGPoint
  let turn: Double
  let impact: Double

  init(rank: Int, count: Int, time: Double, target: CGPoint, span: Double, wet: Bool) {
    let order = Double(rank) / Double(max(1, count - 1))
    let direction = rank.isMultiple(of: 2) ? 1.0 : -1.0
    impact = 0.46 + 0.66 * order + 0.018 * sin(Double(rank) * 4)
    let distance = target.y + span / 2
    let flight = (sqrt(150 * 150 + 4000 * distance) - 150) / 2000
    let age = time - impact
    if age < 0 {
      let elapsed = max(0, flight + age)
      let remaining = 1 - elapsed / flight
      center = CGPoint(
        x: target.x + direction * span * 0.13 * remaining,
        y: -span / 2 + elapsed * (150 + 1000 * elapsed))
      turn = direction * remaining * (1.35 + 0.38 * cos(Double(rank) * 5))
    } else {
      // A short, lossy rebound and a smaller rock back onto a bevel.
      let first = min(1, age / 0.135)
      let second = min(1, max(0, (age - 0.135) / 0.078))
      let bounce = 4 * first * (1 - first) + 0.8 * second * (1 - second)
      let rock = direction * (4 * first * (1 - first) - 1.4 * second * (1 - second))
      center = CGPoint(
        x: target.x + span * 0.044 * rock,
        y: target.y - span * (wet ? 0.045 : 0.118) * bounce)
      turn = rock * 0.22
    }
  }
}

extension DrinkFrame {
  /// Split the airborne print at the rising liquid surface. The lower portion
  /// uses the plate's actual ink, which can be invisible in an opaque drink.
  func cube(
    _ cube: PreparationCube, in context: inout GraphicsContext, at point: CGPoint,
    span: Double, turn: Double, surface: Double? = nil
  ) {
    let box = CGRect(x: point.x - span / 2, y: point.y - span / 2, width: span, height: span)
    guard box.maxY > 0 else { return }
    var dry = context
    if let surface, surface < box.maxY {
      var wet = context
      let below = Path(CGRect(x: box.minX, y: surface, width: span, height: box.maxY - surface))
      wet.clip(to: below)
      if let image = cube.submerged {
        wet.draw(Image(decorative: image, scale: 1), in: box)
      }
      guard surface > box.minY else { return }
      dry.clip(to: below, style: .init(), options: .inverse)
    }
    dry.translateBy(x: point.x, y: point.y)
    dry.scaleBy(x: span, y: span)
    for face in cube.faces(turn: turn) {
      var path = Path()
      path.addLines(face.points)
      path.closeSubpath()
      let color = face.shadow ? RGBA(cube.key).color : paper
      // Slightly stronger against the dark shelf than against a lit drink.
      dry.fill(path, with: .color(color.opacity(face.opacity * 1.42)))
      if !face.bevel, face.points.count == 4 {
        let a = face.points[0], b = face.points[1], d = face.points[3]
        func point(_ u: Double, _ v: Double) -> CGPoint {
          CGPoint(
            x: a.x + u * (b.x - a.x) + v * (d.x - a.x),
            y: a.y + u * (b.y - a.y) + v * (d.y - a.y))
        }
        if engraved {
          dry.stroke(path, with: .color(paper.opacity(0.76)), lineWidth: 0.6 / span)
          if face.shadow {
            var hatch = Path()
            for i in 1...7 {
              let t = Double(i) / 8
              hatch.move(to: point(0, t))
              hatch.addLine(to: point(0.55 - 0.4 * t, t))
            }
            dry.stroke(hatch, with: .color(paper.opacity(0.72)), lineWidth: 0.42 / span)
          }
        }
        var reflection = Path()
        reflection.addLines([
          point(0.08, 0.07), point(0.78, 0.07), point(0.26, 0.12), point(0.09, 0.35),
        ])
        dry.fill(reflection, with: .color(paper.opacity(0.46)))
      }
    }
  }

  func looseIce(
    _ context: inout GraphicsContext, elapsed: Double, fill: Double,
    surface: Double, swish: Double
  ) {
    var glass = context
    glass.clip(to: iceChannel)
    let falling = step.dropIce && !timing && elapsed < DrinkStep.cubeDuration
    if !falling && fill >= 1 && swish == 0, let ice = art.ice {
      draw(ice, in: &glass)
      return
    }
    // An empty glass supports the stack on its base. It floats up to its
    // printed position as the last pour fills the glass.
    let rise = unit((fill - 0.48) / 0.52)
    let buoyancy = rise * rise * (3 - 2 * rise)
    for piece in art.cubes {
      let span = rect.width * piece.span
      let sign = piece.rank.isMultiple(of: 2) ? 1.0 : -1.0
      let dry = piece.dryCenter
      let full = piece.center
      let target = CGPoint(
        x: rect.minX + (dry.x + (full.x - dry.x) * buoyancy) * rect.width + swish * sign * 1.9,
        y: rect.minY + (dry.y + (full.y - dry.y) * buoyancy) * rect.height)
      let drop =
        falling
        ? CubeDrop(
          rank: piece.rank, count: art.cubes.count, time: elapsed,
          target: target, span: span, wet: fill > 0 && target.y > surface) : nil
      cube(
        piece, in: &glass, at: drop?.center ?? target, span: span,
        turn: drop?.turn ?? 0,
        surface: fill > 0 ? surface - span * 0.55 * unit((fill - 0.9) / 0.1) : nil)
    }
  }
}
