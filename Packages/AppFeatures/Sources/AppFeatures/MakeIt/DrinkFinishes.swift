import CocktailPlates
import SwiftUI

extension DrinkFrame {
  private func ease(_ start: Double, _ end: Double) -> Double {
    let t = unit((time - start) / (end - start))
    return t * t * (3 - 2 * t)
  }

  // MARK: - Bitters on foam

  func spoonFoam(_ context: inout GraphicsContext, cap: CGImage) {
    let y = rect.minY + rect.height * (art.foamDots.first?.midY ?? art.rim.y)
    let t = ease(0.51, 1.03)
    if t > 0 {
      var cream = context
      cream.translateBy(x: cx, y: y)
      cream.scaleBy(x: 0.44 + 0.56 * t, y: t)
      cream.translateBy(x: -cx, y: -y)
      draw(cap, in: &cream)
    }
    let lift = 1 - ease(0, 0.52) + ease(0.94, 1.55)
    var spoon = context
    spoon.translateBy(x: cx + 60 * lift, y: y - 6 - (y + 22) * lift)
    spoon.rotate(by: .degrees(-18 - 35 * t))
    metal(
      &spoon, path: Path(roundedRect: CGRect(x: 12, y: -2, width: 108, height: 4), cornerRadius: 2))
    metal(&spoon, path: oval(0, 0, 19, 5))
    if t < 1 {
      spoon.fill(oval(-4 - 10 * t, -5 + 12 * t, 18 * (1 - t), 8 * (1 - t)), with: .color(paper))
    }
  }

  /// Each bead breaks free at rest. Travel to the next mark only after release.
  /// The foam and the level underneath it stay untouched throughout.
  func dotFoam(_ context: inout GraphicsContext) {
    let marks = art.foamDots.map {
      CGRect(
        x: rect.minX + rect.width * $0.minX, y: rect.minY + rect.height * $0.minY,
        width: rect.width * $0.width, height: rect.height * $0.height)
    }
    guard let first = marks.first else { return }
    let amber = engraved ? RGBA(hex: 0x7a1d14).color : Color(red: 0.62, green: 0.215, blue: 0.14)
    if step.finishedDots {
      for mark in marks { context.fill(Path(ellipseIn: mark), with: .color(amber)) }
      return
    }
    let gap = 26.0
    var x = first.midX, y = first.midY - gap
    for (i, mark) in marks.enumerated() {
      let release = 0.65 + 0.62 * Double(i)
      let move = ease(release - 0.51, release - 0.21)
      x += (mark.midX - x) * move
      y += (mark.midY - gap - y) * move
      let age = time - release
      let size = 2.7 * ease(release - 0.22, release)
      if age < 0.155 && size > 0 {
        let fall = unit(age / 0.155)
        let center = mark.midY - (gap - 3) * (1 - fall * fall)
        let bead = oval(mark.midX, center, size, size * (1.25 + 0.32 * fall))
        context.fill(bead, with: .color(amber))
        context.stroke(bead, with: .color(paper.opacity(0.85)), lineWidth: 0.6)
      } else if age >= 0.155 {
        let spread = ease(release + 0.155, release + 0.31)
        let stain = oval(
          mark.midX, mark.midY, mark.width * (0.28 + 0.22 * spread),
          mark.height * (0.85 - 0.35 * spread))
        context.fill(stain, with: .color(amber))
      }
    }
    let lift = 1 - ease(0, 0.4) + ease(2.1, 2.58)
    guard lift < 1 else { return }
    var pipette = context
    pipette.translateBy(x: x + 26 * lift, y: y - (y + 5) * lift)
    pipette.rotate(by: .degrees(26))
    let scale = min(1, max(0.65, (y - 3) / 70))
    pipette.scaleBy(x: scale, y: scale)
    draw(tools.dropper, in: &pipette)
  }

  // MARK: - Salt and sugar

  /// Wet the lip, turn the empty glass over, dip into a shallow dish, then lift
  /// clear before turning it upright. A half rim only contacts half the bed.
  func coatRim(_ context: inout GraphicsContext) {
    let turn = ease(1.24, 1.98) - ease(2.85, DrinkStep.rimDuration)
    let dip = ease(2.02, 2.29) - ease(2.5, 2.79)
    let dishY = 224.0
    let radius = gw / 2 + 2
    let half = art.halfRim
    let reach = half ? radius * 0.61 : radius + 13
    let slide = 1 - ease(1.62, 2.02) + ease(2.79, 3.22)
    let dishX = cx + (half ? reach : 0) + slide * (rect.width + reach + 75)
    let dish = oval(dishX, dishY, reach + 8, reach * 0.16 + 5)
    if slide < 1 {
      context.fill(
        oval(dishX, dishY + 5, reach + 8, reach * 0.16 + 5),
        with: .color(engraved ? .gray : .indigo))
      context.fill(dish, with: .color(blue))
      context.stroke(dish, with: .color(paper), lineWidth: 1.2)
      let bed = oval(dishX, dishY, reach, reach * 0.16 + 2)
      context.fill(bed, with: .color(paper))
      for i in 0..<130 {
        let a = Double(i) * 2.4, r = sqrt(Double(i) / 130)
        let grain = oval(dishX + reach * r * cos(a), dishY + reach * 0.16 * r * sin(a), 0.95, 0.7)
        context.fill(grain, with: .color(.black.opacity(0.37)))
      }
    }
    let pivot = rect.midY
    let inverted = dishY - 30 - (pivot - top)
    var glass = context
    glass.translateBy(x: cx, y: pivot + (inverted - pivot) * turn - 26 * sin(turn * .pi) + 30 * dip)
    glass.rotate(by: .radians(.pi * turn))
    glass.translateBy(x: -cx, y: -pivot)
    if let back = art.back { draw(back, in: &glass) }
    if !engraved { glass.blendMode = .screen }
    draw(time < 2.29 ? art.bareGlass ?? art.glass : art.glass, in: &glass)
    if dip > 0 {
      var front = context
      front.clip(
        to: Path(CGRect(x: dishX - reach - 8, y: dishY, width: 2 * reach + 16, height: 30)))
      front.fill(oval(dishX, dishY, reach, reach * 0.16 + 2), with: .color(paper))
    }
    if time < 1.24 {
      let start = half ? Double.pi / 2 : 0
      let angle = start + ease(0.24, 0.99) * (half ? .pi : 2 * .pi)
      let lift = 1 - ease(0, 0.24) + ease(0.99, 1.24)
      let point = CGPoint(x: cx + radius * cos(angle), y: top + radius * 0.16 * sin(angle))
      var wedge = context
      wedge.translateBy(x: point.x + lift * 32, y: point.y - (point.y + 10) * lift)
      wedge.rotate(by: .degrees(14 * cos(angle)))
      citrus(&wedge)
    }
  }

  private func citrus(_ context: inout GraphicsContext) {
    let rind = step.sugarRim ? Color.orange : Color(red: 0.34, green: 0.68, blue: 0.14)
    let pulp = step.sugarRim ? Color.yellow : Color(red: 0.78, green: 0.88, blue: 0.34)
    func slice(_ radius: Double) -> Path {
      var p = Path()
      p.addArc(
        center: .zero, radius: radius, startAngle: .degrees(180), endAngle: .degrees(360),
        clockwise: false)
      p.closeSubpath()
      return p
    }
    context.fill(slice(25), with: .color(rind))
    context.fill(slice(21), with: .color(paper))
    context.fill(slice(19), with: .color(pulp))
    for i in 0...6 {
      let a = Double(i) * Double.pi / 6
      var p = Path()
      p.move(to: .zero)
      p.addLine(to: CGPoint(x: 19 * cos(a), y: -19 * sin(a)))
      context.stroke(p, with: .color(paper), lineWidth: 1.2)
    }
    for i in 0..<20 {
      let a = Double(i) * .pi / 20
      context.fill(oval(23 * cos(a), -23 * sin(a), 0.85, 0.85), with: .color(.black.opacity(0.35)))
    }
  }
}

extension DrinkFrame {
  // MARK: - Ice top-ups

  /// The packed ice below the lip stays registered to the glass. Only the
  /// upper portion of the print is uncovered as the new pieces land.
  func revealMound(in context: inout GraphicsContext) {
    let fill = step.toppingIce ? unit((time - 0.72) / 1.14) : 0
    guard fill < 1 else { return }
    var mask = Path()
    mask.move(to: CGPoint(x: rect.minX, y: rect.maxY))
    for i in 0...48 {
      let u = Double(i) / 24 - 1
      let edge = top + gw * (0.052 * sqrt(1 - u * u) - fill * (0.135 + 0.2 * (1 - u * u)))
      mask.addLine(to: CGPoint(x: cx + u * gw * 0.51, y: edge))
    }
    mask.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
    mask.closeSubpath()
    context.clip(to: mask)
  }

  func topUpIce(_ context: inout GraphicsContext) {
    let tipY = top * 0.55
    let tipX = cx - gw * 0.19
    let added = step.iceMound == .settled
    for (i, piece) in art.iceChips.enumerated() {
      let progress = Double(i) / Double(art.iceChips.count - 1)
      let age = added ? 1 : time - (0.42 + progress * 1.06)
      guard age >= 0 else { continue }
      let flight = 0.30 + 0.035 * sin(Double(i) * 19)
      let t = unit(age / flight)
      let settle = unit((age - flight) / 0.14)
      let x = cx + piece.center.x * gw
      let y = top + piece.center.y * gw
      let size = piece.radius * gw
      let bounce = 4 * settle * (1 - settle)
      var chip = context
      chip.translateBy(
        x: tipX + (x - tipX) * t - 3 * piece.center.x * bounce,
        y: tipY + (y - tipY) * t * t - size * bounce)
      chip.rotate(by: .radians((piece.rounded ? 0 : piece.angle) - (1 - t) * 4 - (1 - settle)))
      chip.scaleBy(x: size / 6, y: size / 6)
      draw(piece.rounded ? tools.pebble : tools.shard, in: &chip)
    }
    guard !added else { return }
    let lift = 1 - ease(0, 0.42) + ease(1.5, 1.98)
    if lift < 1 {
      var scoop = context
      scoop.translateBy(x: tipX - lift * 70, y: tipY - lift * (tipY + 35))
      scoop.rotate(by: .degrees(16 + 13 * ease(0.3, 1.5) - 32 * lift))
      draw(tools.scoop, in: &scoop)
      let left = 1 - ease(0.4, 1.46)
      for i in 0..<Int(left * 14) {
        var piece = scoop
        let u = Double(i) / 14
        piece.translateBy(x: -17 - u * 46, y: -19 - 5 * sin(u * .pi) - 3 * sin(u * 37))
        piece.scaleBy(x: 0.68, y: 0.67)
        draw(step.iceMound == .addingPebbles ? tools.pebble : tools.shard, in: &piece)
      }
    }
  }
}
