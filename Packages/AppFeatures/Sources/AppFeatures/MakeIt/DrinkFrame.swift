import CocktailPlates
import SwiftUI

/// One frame of the preparation. Position the tools from the very same projection
/// that placed the rim, liquid and ice on the plate.
struct DrinkFrame {
  let step: DrinkStep
  let art: DrinkPreparation
  let time: Double
  let timing: Bool
  let rect: CGRect
  private let sceneHeight: CGFloat
  var engraved: Bool { art.style == .engraved }
  var tools: BarTools { art.style.tools }
  var paper: Color { engraved ? RGBA(hex: 0xf1ece1).color : RisoPalette.paper.color }
  var blue: Color {
    engraved ? RGBA(hex: 0xc0c7c4).color : Color(red: 0.63, green: 0.83, blue: 0.98)
  }

  var cx: CGFloat { rect.minX + rect.width * art.rim.x }
  var top: CGFloat { rect.minY + rect.height * art.rim.y }
  var backRim: CGFloat { step.loadShaker ? 93 : rect.minY + rect.height * art.backRimY }
  var gw: CGFloat { rect.width * art.rimWidth }
  var innerBottom: CGFloat { rect.minY + rect.height * art.floorY }

  init(
    step: DrinkStep, art: DrinkPreparation, time: Double, timing: Bool, size: CGSize, scale: Double,
    offset: Double
  ) {
    self.step = step
    self.art = step.mixingGlass ? Self.mixingGlasses[art.style] ?? art : art
    self.time = time
    self.timing = timing
    sceneHeight = size.height
    // Leave headroom for tools. Return to the finish screen's framing as they lift out.
    let width = MakeItScene.plateSize.width * scale
    let height = width * CGFloat(self.art.glass.height) / CGFloat(self.art.glass.width)
    rect = CGRect(
      x: (size.width - width) / 2, y: (size.height - height) / 2 + offset,
      width: width, height: height)
  }

  func unit(_ x: Double) -> Double { min(1, max(0, x)) }

  func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))
  }

  private static let mixingGlasses = PlateArtStyle.allCases.reduce(
    into: [PlateArtStyle: DrinkPreparation]()
  ) { glasses, style in
    glasses[style] = DrinkPreparation(
      PlateRequest(
        spec: PlateSpec(
          name: "Mixing glass", glass: .highball, fill: 0.72,
          color: PlateColor(r: 203, g: 208, b: 207), ice: .cubes),
        style: style, layout: .glass(.init(aspect: 0.75, padding: 0.08)),
        ground: .black.untextured.clear, pixelWidth: 384))
  }

  /// During the pour, tint the grain with only the ingredients already in the glass.
  /// Ease into the unmodified print as the last ingredient lands, including floats.
  private func tint(_ context: inout GraphicsContext, index: Int, portion: Double) {
    let before = index > 0 ? step.pours[index - 1].mixture : step.initial
    let after = index < step.pours.count ? step.pours[index].mixture : before
    let t = before.volume == 0 ? 1 : portion
    let a = RGBA(before.color).mix(RGBA(after.color), t)
    let final = !step.mixingGlass && step.endFill >= 0.999
    let reveal: Double
    if !final {
      reveal = 0
    } else if index == step.pours.count
      || (step.pours[index].transfer && step.pours[index].fill >= 0.999)
    {
      reveal = 1
    } else {
      reveal = index == step.pours.count - 1 ? portion : 0
    }
    guard reveal < 1 else { return }
    let source = RGBA(art.color)
    var ink = ColorMatrix()
    let keep = 0.18
    ink.r1 = Float(keep + (1 - keep) * reveal)
    ink.g2 = ink.r1
    ink.b3 = ink.r1
    ink.r5 = Float((a.red - source.red * keep) * (1 - reveal))
    ink.g5 = Float((a.green - source.green * keep) * (1 - reveal))
    ink.b5 = Float((a.blue - source.blue * keep) * (1 - reveal))
    let density = before.opacity + (after.opacity - before.opacity) * t
    let saturation = max(a.red, a.green, a.blue) - min(a.red, a.green, a.blue)
    ink.a4 = Float(1 - 0.62 * (1 - reveal) * (1 - max(density, saturation)))
    context.addFilter(.colorMatrix(ink))
  }

  var iceChannel: Path {
    Path { path in
      path.move(to: CGPoint(x: cx + gw / 2, y: 0))
      for p in art.iceChannel {
        path.addLine(to: CGPoint(x: rect.minX + rect.width * p.x, y: rect.minY + rect.height * p.y))
      }
      path.addLine(to: CGPoint(x: cx - gw / 2, y: 0))
      path.closeSubpath()
    }
  }

  func paint(_ context: inout GraphicsContext) {
    if step.rim && time < DrinkStep.rimDuration {
      coatRim(&context)
      return
    }
    if step.shake && (timing || time >= step.shakeStart) { shaker(&context); return }
    if step.pours.contains(where: \.bittersDash), !timing {
      // Frame the inverted bottle and glass together, anchored at the counter.
      // Hold still through all the dashes, then ease back to serving size.
      let fit = min(1, sceneHeight / (sceneHeight - backRim + PourMotion.dasherHeadroom))
      let t = unit((time - step.pourEnd) / 0.4)
      let zoom = fit + (1 - fit) * t * t * (3 - 2 * t)
      context.translateBy(x: cx * (1 - zoom), y: sceneHeight * (1 - zoom))
      context.scaleBy(x: zoom, y: zoom)
    }
    let count = step.pours.count
    let phase =
      timing
      ? Double(count) : min(Double(count), max(0, (time - step.pourStart) / step.pourDuration))
    let n = Int(phase)
    if step.loadShaker {
      openShaker(&context, phase: phase)
      return
    }
    if step.empty {
      let t = unit(time / 1.5)
      let angle = sin(t * .pi)
      // Keep a tall mixing glass in frame even at full tilt.
      context.translateBy(x: cx + 48 * angle, y: top + (100 - top) * angle)
      context.rotate(by: .degrees(105 * angle))
      context.translateBy(x: -cx, y: -top)
    }
    if let back = art.back { draw(back, in: &context) }
    if step.empty {
      let t = unit(time / 1.5)
      if let chip = step.mixingChip {
        mixingChips(&context, chip: chip, emptying: t)
      } else if let ice = Self.mixingCubes[art.style], t < 0.65 {
        let fall = unit((t - 0.32) / 0.32)
        context.draw(
          Image(decorative: ice, scale: 1),
          in:
            CGRect(x: cx - 28 + fall * 66, y: innerBottom - 51 - fall * 126, width: 56, height: 56))
      }
    }
    let portion = n == count ? 1 : PourMotion(progress: phase - Double(n)).landed(step.pours[n])
    let previous = n > 0 ? step.pours[n - 1].fill : step.startFill
    let fill = n == count ? step.endFill : previous + (step.pours[n].fill - previous) * portion
    let level = art.surface(at: fill, in: rect)
    let surface = level.midY

    // Submerge the tool under the liquid print. The ice and front wall
    // are drawn later, so they also occlude its path around the glass.
    let mixing = (step.stir || step.muddle) && (timing || time >= step.toolStart)
    if step.pressedMint && !step.muddle && !step.isLast {
      mint(&context, pressure: 0, bottom: innerBottom, width: gw)
    }
    if mixing {
      mixingTool(&context, surface: fill > 0 ? surface : nil)
    }
    if fill > 0 {
      var liquid = context
      if fill < 1 {
        // The back half of the ellipse bounds the ink. The front half
        // catches the light, beneath the ice and the front wall.
        var mask = Path()
        mask.addRelativeArc(
          center: .zero, radius: 1, startAngle: .degrees(180), delta: .degrees(180),
          transform: CGAffineTransform(translationX: level.midX, y: surface)
            .scaledBy(x: level.width / 2, y: level.height / 2))
        mask.addLine(to: CGPoint(x: rect.maxX, y: surface))
        mask.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        mask.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        mask.addLine(to: CGPoint(x: rect.minX, y: surface))
        mask.closeSubpath()
        liquid.clip(to: mask)
        liquid.opacity *= unit(fill / 0.025)
      }
      tint(&liquid, index: n, portion: portion)
      draw(art.liquid, in: &liquid)
      if fill < 1 {
        let sheen = unit(fill / 0.025) * unit((1 - fill) / 0.08)
        let reflection = Path(ellipseIn: level)
        context.fill(reflection, with: .color(paper.opacity(0.29 * sheen)))
        context.stroke(reflection, with: .color(paper.opacity(0.52 * sheen)), lineWidth: 0.65)
      }
    }
    if step.blend { whirl(&context, surface: surface) }
    let iceTime = time - step.iceStart
    let stirring = timing ? time : max(0, time - step.toolStart)
    let swish = step.stir ? sin(stirring * 6) * (timing ? 1 : unit(step.duration - time)) : 0
    if step.ice && step.mixingGlass, let chip = step.mixingChip {
      mixingChips(&context, chip: chip)
    } else if step.ice, timing || iceTime >= 0, !art.cubes.isEmpty {
      looseIce(&context, elapsed: iceTime, fill: fill, surface: surface, swish: swish)
    } else if step.ice, timing || iceTime >= 0, let ice = art.ice {
      let t =
        step.dropIce && !timing
        ? unit(iceTime / (step.iceAfterPour ? 0.75 : count > 0 ? 0.46 : 0.97)) : 1
      let lift = t < 0.78 ? 1 - pow(t / 0.78, 2) : 0.04 * sin((t - 0.78) / 0.22 * .pi)
      var cube = context
      // Clip in glass coordinates before moving any ice. A packed bed can
      // shift slightly with the spoon, but it can't tilt as one solid block.
      cube.clip(to: iceChannel)
      let pivot = (innerBottom + top) / 2
      cube.translateBy(x: cx + swish * (art.packedIce ? 1.2 : 3), y: pivot - lift * innerBottom)
      if !art.packedIce { cube.rotate(by: .degrees(24 * (1 - t) + 5 * swish)) }
      cube.translateBy(x: -cx, y: -pivot)
      if step.iceMound == .reserved || step.toppingIce {
        revealMound(in: &cube)
      }
      draw(ice, in: &cube)
      if step.toppingIce || step.iceMound == .settled { topUpIce(&context) }
    }
    if time >= step.pourStart {
      pour(&context, phase: phase, rim: top, width: gw, surface: surface)
    }
    if step.garnish, let garnish = art.garnish {
      let t = unit((time - step.pourEnd - 0.08) / 0.92)
      var fruit = context
      fruit.translateBy(x: cx + 23 * (1 - t), y: top - (1 - t * t) * innerBottom)
      fruit.rotate(by: .degrees(44 * (1 - t)))
      fruit.translateBy(x: -cx, y: -top)
      draw(garnish, in: &fruit)
    }
    if step.garnish && art.garnish == nil { sprinkle(&context, surface: surface) }
    if step.spoonFoam || step.foamBitters || step.finishedDots, let cap = art.foamCap {
      if step.spoonFoam { spoonFoam(&context, cap: cap) } else { draw(cap, in: &context) }
    }
    if step.foamBitters || step.finishedDots { dotFoam(&context) }
    if step.warm { steam(&context) }
    if step.straws && !step.garnish {
      let t = unit((time - step.pourEnd) / 0.95)
      var straw = context
      straw.translateBy(x: cx + gw * 0.24, y: top - (1 - t * t) * (top + 42))
      straw.rotate(by: .degrees(14))
      let tube = Path(CGRect(x: -2.4, y: -46, width: 4.8, height: 64))
      straw.fill(tube, with: .color(paper))
      straw.stroke(tube, with: .color(blue), lineWidth: 0.7)
    }
    if let color = step.sidePour {
      var side = context
      let t = unit(time / 1.2)
      side.translateBy(x: rect.maxX + 25 + 75 * (1 - t) * (1 - t), y: rect.maxY - 55)
      let shot = Path { p in
        p.addLines([
          CGPoint(x: -18, y: 0), CGPoint(x: 18, y: 0),
          CGPoint(x: 14, y: 43), CGPoint(x: -14, y: 43),
        ])
        p.closeSubpath()
      }
      side.stroke(shot, with: .color(paper.opacity(0.8)), lineWidth: 1)
      side.stroke(oval(0, 0, 18, 3), with: .color(paper), lineWidth: 0.75)
      side.clip(to: shot)
      side.fill(
        Path(CGRect(x: -18, y: 8, width: 36, height: 30)),
        with: .color(RGBA(color).color.opacity(0.68)))
      side.fill(oval(0, 8, 17, 3), with: .color(RGBA(color).color))
    }
    var glass = context
    if !engraved { glass.blendMode = .screen }
    draw(art.glass, in: &glass)
    if mixing {
      // The handle crosses in front of the back rim. Reuse the same pose
      // above the opening while the front rim still covers the shaft.
      var handle = context
      handle.clip(to: Path(CGRect(x: 0, y: 0, width: rect.maxX + gw, height: top)))
      mixingTool(&handle)
    }
  }

  func draw(_ layer: CGImage, in context: inout GraphicsContext) {
    context.draw(Image(decorative: layer, scale: 1), in: rect)
  }

  private func pour(
    _ context: inout GraphicsContext, phase: Double, rim: CGFloat, width: CGFloat,
    surface: CGFloat? = nil
  ) {
    let n = Int(phase)
    guard n < step.pours.count else { return }
    let progress = phase - Double(n)
    let pour = step.pours[n]
    let color = RGBA(pour.transfer && pour.fill >= 0.999 ? art.color : pour.color)
    let x = cx - width * 0.06
    let motion = PourMotion(progress: progress)
    let scale = min(1, rim / 96)
    let pose = motion.vessel(pour, shaker: step.usesShaker, backRim: backRim)
    let y = pose?.y ?? scale * motion.lipHeight
    let clearMixer = pour.bottle != nil && pour.color.hex == "#f1eee4"
    let stream = clearMixer ? blue.opacity(0.49) : color.color
    let head = motion.head, tail = motion.tail
    if pour.dashes > 0 {
      // Each flick releases one dose. Drops already in flight fall independently.
      for i in 0..<pour.dashes {
        let release = motion.release(i, pour)
        let t = (progress - release) / motion.flight(pour)
        guard t >= 0, t < 1 else { continue }
        let origin =
          PourMotion(progress: release).vessel(pour, shaker: step.usesShaker, backRim: backRim)?.y
          ?? y
        let fall = pour.bittersDash ? t * (0.35 + 0.65 * t) : t * t
        let dropY = origin + ((surface ?? rim + 24) - origin) * fall
        let drop =
          pour.bittersDash ? oval(x, dropY, 3.6, 5 + 4 * t) : oval(x, dropY, 2.9, 3.2 + 3 * t)
        context.fill(drop, with: .color(stream))
        context.stroke(drop, with: .color(paper.opacity(0.66)), lineWidth: 0.7)
      }
    } else if head > tail {
      // The surface in a tin is hidden. Let the front wall cut the stream
      // at the curved lip, including the last drops as the measure lifts.
      let fall = (surface ?? (rim + width / 2)) - y
      var path = Path()
      path.move(to: CGPoint(x: x, y: y + fall * tail * tail))
      path.addLine(to: CGPoint(x: x, y: y + fall * head * head))
      let thickness: CGFloat = pour.transfer ? 6 : 2 + 2.5 * motion.flow
      context.stroke(
        path, with: .color(stream),
        style: StrokeStyle(
          lineWidth: thickness, lineCap: .round))
      var edge = context
      edge.translateBy(x: -thickness * 0.37, y: 0)
      edge.stroke(
        path, with: .color(paper.opacity(0.65)),
        style: StrokeStyle(lineWidth: 0.85, lineCap: .round))
      if let surface, head == 1 {
        let ripple = (progress * 5).truncatingRemainder(dividingBy: 1)
        context.stroke(
          oval(x, surface, 3 + ripple * width * 0.17, 1 + ripple * 4),
          with: .color(paper.opacity(1 - ripple)), lineWidth: 1)
      }
    }
    var tool = context
    // Lift the empty tool independently of the falling tail.
    let lift = motion.lift * motion.lift
    tool.translateBy(x: x - (pour.bittersDash ? 22 : 78) * lift, y: y - (y + 90) * lift)
    if let pose {
      tool.rotate(by: .degrees(pose.degrees))
      tool.scaleBy(x: pose.scale, y: pose.scale)
      tool.translateBy(x: -pose.pivot.x, y: -pose.pivot.y)
      if let bottle = pour.bottle {
        draw(bottle, in: &tool)
      } else if step.usesShaker {
        draw(tools.tin, in: &tool)
        draw(tools.strainer, in: &tool)
      } else {
        draw(tools.mouth, in: &tool)
        draw(tools.tin, in: &tool)
      }
    } else {
      tool.scaleBy(x: scale, y: scale)
      // Position the lowest point of the projected ellipse on the stream.
      let lip = motion.lowPoint
      tool.translateBy(x: -lip.x, y: -lip.y)
      var cup = tool
      cup.rotate(by: .radians(motion.angle))
      draw(tools.jigger, in: &cup)
      guard motion.depth > 0 else { return }
      // Rotate only the opening. The free surface stays horizontal in world
      // coordinates, so only the downhill edge is wet as the cup empties.
      let opening = oval(0, 0, 17.6, 2.55).applying(CGAffineTransform(rotationAngle: motion.angle))
      var inside = tool
      inside.clip(to: opening)
      let liquid = CGRect(
        x: -19, y: lip.y * 17.6 / 19 - motion.depth, width: 38, height: motion.depth)
      inside.fill(Path(liquid), with: .color(stream))
      if motion.flow > 0 {
        // A bead crosses the rolled edge while the measure feeds the stream.
        let r = 2.4 * motion.flow
        tool.fill(oval(lip.x, lip.y - 0.7, r, r), with: .color(stream))
      }
    }
  }

  func draw(_ part: BarTool, in context: inout GraphicsContext) {
    guard let image = part.image else { return }
    context.draw(Image(decorative: image, scale: 1), in: part.frame)
  }

  private func mixingTool(_ context: inout GraphicsContext, surface: CGFloat? = nil) {
    let elapsed = timing ? time : time - step.toolStart
    let lift = timing ? 0 : 1 - min(unit(elapsed / 0.35), unit((step.duration - time) / 0.42))
    let bottom = step.loadShaker ? 211 : innerBottom
    let width = step.loadShaker ? 84 : gw
    var tool = context
    if step.muddle {
      let phase = (elapsed - 0.35) * 2.8 * Double.pi
      let pressure = max(0, cos(phase))
      let foot = bottom - 6 - 22 * max(0, -cos(phase)) - lift * (bottom + 4)
      if step.pressedMint { mint(&context, pressure: pressure, bottom: bottom, width: width) }
      tool.translateBy(x: cx + 4 * sin(phase), y: foot)
      tool.rotate(by: .degrees(4 * sin(phase)))
      tool.scaleBy(x: min(1, width / 46), y: min(1, (bottom - 39) / 194))
      draw(tools.muddler, in: &tool)
      return
    }

    let turn = elapsed * 6
    let x = cos(turn)
    let y = bottom - 19 + 4 * sin(turn) - lift * (bottom + 12)
    let angle = 0.08 * x
    let tip = cx + x * width * 0.23
    tool.translateBy(x: tip, y: y)
    tool.rotate(by: .radians(angle))
    let length = max(48, bottom - 32)
    let handle = Path(
      roundedRect: CGRect(x: -1.7, y: -length, width: 3.4, height: length), cornerRadius: 1)
    metal(&tool, path: handle)
    metal(&tool, path: oval(0, 0, 6, 12))
    metal(&tool, path: oval(0, -length, 3.5, 6))
    for i in stride(from: 14.0, to: length - 6, by: 6) {
      var twist = Path()
      twist.move(to: CGPoint(x: -1.7, y: -i)); twist.addLine(to: CGPoint(x: 1.7, y: -i - 3))
      tool.stroke(twist, with: .color(paper), lineWidth: 1.2)
    }
    if let surface, y > surface {
      let contact = tip + (y - surface) * tan(angle)
      context.stroke(oval(contact, surface, 7, 1.6), with: .color(paper.opacity(0.6)), lineWidth: 1)
    }
  }

  private func mint(
    _ context: inout GraphicsContext, pressure: Double, bottom: CGFloat, width: CGFloat
  ) {
    for i in 0..<6 {
      let sign = i.isMultiple(of: 2) ? -1.0 : 1.0
      var leaf = context
      leaf.translateBy(
        x: cx + sign * (width * 0.16 + 3 * pressure), y: bottom - 7 - Double(i / 2) * 4)
      leaf.rotate(by: .degrees(sign * (-18 - Double(i / 2) * 22 + pressure * 12)))
      leaf.scaleBy(x: sign, y: 1 - 0.22 * pressure)
      let blade = Path { p in
        p.move(to: CGPoint(x: -8, y: 0))
        p.addQuadCurve(to: CGPoint(x: 11, y: 0), control: CGPoint(x: 1, y: -12))
        p.addQuadCurve(to: CGPoint(x: -8, y: 0), control: CGPoint(x: 2, y: 12))
      }
      leaf.fill(
        blade,
        with: .color(
          i < 3
            ? Color(red: 0.19, green: 0.48, blue: 0.24) : Color(red: 0.37, green: 0.62, blue: 0.28))
      )
      var vein = Path()
      vein.move(to: CGPoint(x: -8, y: 0)); vein.addLine(to: CGPoint(x: 8, y: 0))
      leaf.stroke(vein, with: .color(paper.opacity(0.7)), lineWidth: 0.8)
    }
  }

  func metal(_ context: inout GraphicsContext, path: Path) {
    let b = path.boundingRect
    if engraved {
      context.fill(path, with: .color(RGBA(hex: 0x303639).color))
      context.stroke(path, with: .color(paper), lineWidth: 0.75)
      var detail = context
      detail.clip(to: path)
      var lines = Path()
      for y in stride(from: b.minY, through: b.maxY, by: 2) {
        lines.move(to: CGPoint(x: b.midX - 0.3, y: y))
        lines.addLine(to: CGPoint(x: b.maxX, y: y - 2))
      }
      detail.stroke(lines, with: .color(paper.opacity(0.8)), lineWidth: 0.45)
      return
    }
    context.fill(
      path,
      with: .linearGradient(
        Gradient(colors: [blue, paper, Color.gray, .black, blue]),
        startPoint: CGPoint(x: b.minX, y: 0), endPoint: CGPoint(x: b.maxX, y: 0)))
    context.stroke(path, with: .color(paper.opacity(0.8)), lineWidth: 0.8)
  }

  // A separate block from the same renderer, for ice discarded at straining.
  private static let mixingCubes = PlateArtStyle.allCases.reduce(into: [PlateArtStyle: CGImage]()) {
    cubes, style in
    let spec = PlateSpec(
      name: "Ice", glass: .heavy, fill: 0.7,
      color: PlateColor(r: 192, g: 218, b: 240), ice: .block)
    cubes[style] =
      DrinkPreparation(
        PlateRequest(
          spec: spec, style: style, layout: .glass(.init(aspect: 1)),
          ground: .black.untextured.clear, pixelWidth: 144))?.ice
  }

  private func mixingChips(
    _ context: inout GraphicsContext, chip: BarTool, emptying: Double? = nil
  ) {
    let pitch = min(11, gw / 7.5)
    for i in 0..<42 {
      let n = Double(i)
      let x = (Double(i % 7) - 3 + 0.18 * cos(n * 7)) * pitch
      let y = innerBottom - pitch * (0.65 + 0.85 * Double(i / 7) + 0.17 * sin(n * 3))
      var piece = context
      if let emptying {
        let exit = 0.43 + 0.003 * (41 - n) + 0.026 * sin(n * 4.3)
        let t = unit(1 + (emptying - exit) / 0.20)
        let fall = max(0, emptying - exit)
        if t == 1 {
          // After the lip, gravity acts in screen coordinates, independently of the glass.
          let angle = sin(emptying * .pi)
          piece.translateBy(x: cx, y: top)
          piece.rotate(by: .degrees(-105 * angle))
          let atLip = sin(exit * .pi)
          let rotation = 105 * atLip * .pi / 180
          let dx = 48 * (atLip - angle) + x * cos(rotation) + 6 * sin(rotation)
          let dy = (100 - top) * (atLip - angle) + x * sin(rotation) - 6 * cos(rotation)
          piece.translateBy(x: dx + (232 + 64 * sin(n)) * fall, y: dy + 1980 * fall * fall)
        } else {
          piece.translateBy(x: cx + x, y: y - (y - top + 6) * t * t)
        }
      } else {
        let t = step.dropIce && !timing ? unit((time - 0.012 * n) / 0.50) : 1
        piece.translateBy(x: cx + x + 2 * sin(time * 6 + n), y: -10 + (y + 10) * t * t)
      }
      piece.rotate(by: .radians(n))
      piece.scaleBy(x: pitch / 11, y: pitch / 11)
      draw(chip, in: &piece)
    }
  }

  private func openShaker(_ context: inout GraphicsContext, phase: Double) {
    let rim = 99.0
    var body = context
    body.translateBy(x: cx, y: rim + 29)
    draw(tools.mouth, in: &body)
    pour(&context, phase: phase, rim: rim, width: 84)
    if step.addMixingIce, let chip = step.mixingChip {
      for i in 0..<25 {
        let t = unit((time - step.pourEnd - Double(i) * 0.021) / 0.50)
        guard t > 0, t < 1 else { continue }
        var piece = context
        piece.translateBy(x: cx + 30 * sin(Double(i) * 2.4), y: -12 + 145 * t * t)
        piece.rotate(by: .radians(Double(i) + t * 2.4))
        draw(chip, in: &piece)
      }
    } else if step.addMixingIce, let cubes = Self.mixingGlasses[art.style]?.cubes {
      for (i, piece) in cubes.prefix(3).enumerated() {
        let t = time - step.pourEnd - [0.0, 0.19, 0.44][i]
        guard t > 0 && t < 0.45 else { continue }
        let x = [-15.0, 14.0, -3.0][i] + (0.3 - t) * [22.0, -26.0, 32.0][i]
        let y = -24 + t * (95 + 1000 * t)
        cube(
          piece, in: &context, at: CGPoint(x: cx + x, y: y), span: 45,
          turn: t * [4.2, -5.3, 3.7][i])
      }
    }
    let keepOpen = step.stir || step.muddle
    if keepOpen && (timing || time >= step.toolStart) { mixingTool(&context) }
    // Everything entering the mouth goes behind the opaque front wall.
    draw(tools.tin, in: &body)
    guard !keepOpen, step.sealShaker, time > step.toolStart else { return }
    let close = unit((time - step.toolStart) / 0.48)
    body.translateBy(x: 0, y: -125 * (1 - close * close))
    draw(tools.lid, in: &body)
  }

  private func shaker(_ context: inout GraphicsContext) {
    let time = timing ? time : time - step.shakeStart
    let phase = time * 5 * Double.pi
    let strength = timing ? 1 : min(unit(time * 3), unit((step.duration - self.time) * 3))
    context.translateBy(
      x: cx + strength * 54 * sin(phase), y: 128 - strength * 29 * sin(phase))
    context.rotate(by: .degrees(strength * (32 + 12 * cos(phase))))
    draw(tools.tin, in: &context)
    draw(tools.lid, in: &context)
  }

  private func whirl(_ context: inout GraphicsContext, surface: Double) {
    let spin = unit((time - step.toolStart) / 2.8)
    guard spin > 0 && spin < 1 else { return }
    for i in 0..<44 {
      let depth = Double(i) / 44
      let angle = spin * 45 + Double(i) * 1.75
      let radius = gw * 0.34 * (1 - depth * 0.8)
      let y = surface + (innerBottom - surface) * depth
      context.fill(
        oval(cx + radius * cos(angle), y + radius * 0.12 * sin(angle), 3, 1.5),
        with: .color(paper.opacity(sin(spin * .pi) * 0.8)))
    }
  }

  private func sprinkle(_ context: inout GraphicsContext, surface: Double) {
    for i in 0..<70 {
      let t = unit((time - step.pourEnd - Double(i) * 0.009) / 0.65)
      let angle = Double(i) * 2.4
      let radius = gw * 0.35 * Double(i % 11) / 11
      let y = surface + radius * 0.15 * sin(angle)
      context.fill(
        oval(cx + radius * cos(angle), y - (1 - t * t) * (y + 3), 1.1, 1.2),
        with: .color(.brown))
    }
  }

  private func steam(_ context: inout GraphicsContext) {
    for i in -1...1 {
      let t = (time + Double(i + 1) / 3).truncatingRemainder(dividingBy: 1)
      var path = Path()
      let x = cx + Double(i) * 14, y = top - 45 * t
      path.move(to: .init(x: x, y: y))
      path.addCurve(
        to: .init(x: x, y: y - 36), control1: .init(x: x - 14, y: y - 12),
        control2: .init(x: x + 14, y: y - 24))
      context.stroke(path, with: .color(paper.opacity(0.45 * sin(.pi * t))), lineWidth: 2)
    }
  }
}

extension RGBA {
  init(_ ink: PlateColor) {
    self.init(red: Double(ink.r) / 255, green: Double(ink.g) / 255, blue: Double(ink.b) / 255)
  }
}

/// Fractions of a single pour, from picking up the measure to lifting it away.
struct PourMotion {
  let progress: Double
  // 114 pt bottle, 24 pt recoil, 10 pt clearance at the rim and a little air above.
  static let dasherHeadroom: CGFloat = 155

  private func ramp(_ start: Double, _ end: Double) -> Double {
    min(1, max(0, (progress - start) / (end - start)))
  }

  var lift: Double { 1 - ramp(0, 0.17) + ramp(0.77, 1) }
  var tip: Double {
    let t = ramp(0.12, 0.79)
    return t * t * (3 - 2 * t)
  }
  var angle: Double { tip * 100 * .pi / 180 }
  // Raise the base as the measure tips, keeping it clear of the receiving vessel.
  var lipHeight: Double { 13 + 50 * pow(sin(min(angle, .pi / 2)), 2) }
  var head: Double { ramp(0.26, 0.42) }
  var tail: Double { ramp(0.70, 0.83) }
  var flow: Double { ramp(0.26, 0.32) * (1 - ramp(0.55, 0.70)) }
  var depth: Double { (3.5 + 1.8 * flow) * (1 - ramp(0.50, 0.70)) }

  func release(_ index: Int, _ pour: DrinkStep.Pour) -> Double {
    let count = Double(pour.dashes)
    if pour.bittersDash {
      let spacing = min(0.23, 0.46 / max(1, count - 1))
      return 0.46 + (Double(index) - (count - 1) / 2) * spacing
    }
    return 0.26 + 0.44 * (Double(index) + 0.5) / count
  }

  func flight(_ pour: DrinkStep.Pour) -> Double { pour.bittersDash ? 0.13 : 0.16 }

  func landed(_ pour: DrinkStep.Pour) -> Double {
    guard pour.dashes > 0 else { return ramp(0.42, 0.83) }
    var total = 0.0
    for i in 0..<pour.dashes {
      let arrival = release(i, pour) + flight(pour)
      total += ramp(arrival, arrival + 0.03)
    }
    return total / Double(pour.dashes)
  }

  // Accelerate into the stop, then spring back and hold before the next dash.
  private func strike(_ pour: DrinkStep.Pour) -> Double {
    var strength = 0.0
    for i in 0..<pour.dashes {
      let beat = release(i, pour)
      let stroke = progress < beat ? ramp(beat - 0.065, beat) : 1 - ramp(beat, beat + 0.125)
      strength = max(strength, stroke * stroke)
    }
    return strength
  }

  struct Vessel {
    let pivot: CGPoint
    let degrees: Double
    let scale: CGFloat
    let y: CGFloat
  }

  /// Keep the full rotated silhouette off the back edge of the receiving glass.
  /// Scale once for the available space so the vessel never changes size mid-pour.
  func vessel(_ pour: DrinkStep.Pour, shaker: Bool, backRim: CGFloat) -> Vessel? {
    guard pour.transfer || pour.bottle != nil else { return nil }
    let pivot: CGPoint
    let bounds: CGRect
    let degrees: Double
    let scale: CGFloat
    if let bottle = pour.bottle {
      // A bottle is held across the frame. Keep the spout over the drink
      // and let the far end leave the scene rather than shrinking the label.
      pivot = CGPoint(x: pour.dashes > 0 ? 1 : 8, y: 0)
      if pour.bittersDash {
        let snap = strike(pour)
        let y = backRim - 10 - 24 * (1 - snap)
        return Vessel(pivot: pivot, degrees: 160 + 10 * snap, scale: 1, y: y)
      }
      bounds = bottle.frame.insetBy(dx: bottle.frame.width * 0.10, dy: 0)
      scale = 1
      let flick =
        pour.dashes > 0 ? cos((progress - 0.26) * 2 * .pi * Double(pour.dashes) / 0.44) : 0
      degrees = 85 + 17 * tip + (pour.dashes > 0 ? (8 - 6 * flick) * flow : 0)
    } else {
      pivot = shaker ? CGPoint(x: 16, y: -69) : CGPoint(x: 42, y: -29)
      bounds = BarTools.pouringBounds(shaker: shaker)
      scale = min(0.56, (backRim - 12) / 132)
      degrees = 78 + 28 * tip
    }
    let projection = bounds.offsetBy(dx: -pivot.x, dy: -pivot.y)
      .applying(CGAffineTransform(rotationAngle: degrees * .pi / 180))
    let y = max(9, backRim - 11 - projection.maxY * scale)
    return Vessel(pivot: pivot, degrees: degrees, scale: scale, y: y)
  }

  /// Rotate the ellipse's two axes and take their projection onto gravity.
  /// The support point in that direction is the bottom of the tilted rim.
  var lowPoint: CGPoint {
    let a = 19.0, b = a * 0.145
    let s = sin(angle), c = cos(angle)
    let bottom = hypot(a * s, b * c)
    return CGPoint(x: (a * a - b * b) * s * c / bottom, y: bottom)
  }
}
