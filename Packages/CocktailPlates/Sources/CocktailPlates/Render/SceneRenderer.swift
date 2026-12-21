import CoreGraphics
import CoreText
import Foundation
import Synchronization

/// Draws a `PlateScene` into a bitmap with CoreGraphics: the subset of SVG the styles use
/// (paths, circles, text, clip paths, a vertical gradient, dot patterns, multiply, and the riso
/// grain and paper filters).
final class SceneRenderer {
  private let scene: PlateScene
  private let width: Int
  private let height: Int
  private let defs: [String: PlateDef]
  private let space = CGColorSpace(name: CGColorSpace.sRGB)!
  /// How ink (`PlateStyle.multiply`) combines with what's under it.
  private var inkBlend: CGBlendMode { scene.screen ? .screen : .multiply }
  private var device: CGRect { CGRect(x: 0, y: 0, width: width, height: height) }
  /// Reused offscreen buffers for isolated groups, one per nesting level.
  private var offscreens: [CGContext] = []
  private var depth = 0

  /// Held while painting a shape or text that mixes with what's under it. Core Graphics (macOS
  /// 27) mixes up threads that do so at the same time, even in separate contexts: now and then
  /// an edge takes another thread's colour (#235). Plain opaque paint is safe and most of the
  /// work, halftone dots above all, so it stays outside and renders still overlap.
  private static let mixing = Mutex(())

  init(_ scene: PlateScene, width: Int, height: Int) {
    self.scene = scene
    self.width = width
    self.height = height
    var defs: [String: PlateDef] = [:]
    for d in scene.defs {
      switch d {
      case .clip(let id, _), .linearGradient(let id, _, _, _), .dotPattern(let id, _, _, _, _),
        .filter(let id, _):
        defs[id] = d
      }
    }
    self.defs = defs
  }

  /// Renders the whole scene: opaque (the paper covers the frame), or on a transparent canvas
  /// for a clear ground (`PlateScene.isClear`).
  func render() -> CGImage? { render(nodes: scene.nodes, opaque: !scene.isClear, fade: true) }

  /// Renders some of the scene's nodes: opaque when they include the ground, else on a
  /// transparent canvas, where ink and screen passes keep their own colour (an app icon's layer).
  func render(nodes: some Sequence<PlateNode>, opaque: Bool, fade drawsFade: Bool = false)
    -> CGImage?
  {
    let alpha = opaque ? CGImageAlphaInfo.noneSkipFirst : .premultipliedFirst
    guard
      let ctx = CGContext.bitmap(
        width: width, height: height, space: space,
        bitmapInfo: alpha.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    else { return nil }
    ctx.interpolationQuality = .high
    ctx.setShouldSubpixelPositionFonts(true)
    let vb = scene.viewBox
    // SVG user space: y down, the viewBox filling the bitmap.
    ctx.translateBy(x: 0, y: CGFloat(height))
    ctx.scaleBy(x: CGFloat(width) / vb.width, y: -CGFloat(height) / vb.height)
    ctx.translateBy(x: -vb.minX, y: -vb.minY)
    let root = ResolvedStyle()
    for node in nodes { draw(node, root, ctx) }
    if drawsFade, let fade = scene.fade {
      let colors = [cgColor(fade.color, 0), cgColor(fade.color, 1)] as CFArray
      // On a transparent canvas the drawing fades out instead of the ground fading in.
      if !opaque { ctx.setBlendMode(.destinationOut) }
      if let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) {
        ctx.saveGState()
        ctx.clip(to: CGRect(x: vb.minX, y: fade.from, width: vb.width, height: vb.maxY - fade.from))
        ctx.drawLinearGradient(
          gradient, start: CGPoint(x: 0, y: fade.from), end: CGPoint(x: 0, y: fade.to),
          options: [.drawsAfterEndLocation])
        ctx.restoreGState()
      }
    }
    return ctx.makeImage()
  }

  // MARK: Nodes

  private func draw(_ node: PlateNode, _ inherited: ResolvedStyle, _ ctx: CGContext) {
    let st = node.style
    var rs = inherited.merged(st)
    ctx.saveGState()
    defer { ctx.restoreGState() }
    if let o = st.offset { ctx.translateBy(x: o.x, y: o.y) }
    if let clip = st.clip { applyClip(clip, ctx) }
    if let fid = st.filter, case .filter(_, let filter)? = defs[fid] {
      switch filter {
      case .paper:
        // The filter's output ignores the element: a speckle over the sheet.
        drawPaper(blend: st.multiply, opacity: st.opacity ?? 1, ctx)
      case .ink:
        isolated(blend: st.multiply, opacity: st.opacity, mask: filter, ctx) { off in
          self.drawContent(node, rs, off)
        }
      }
      return
    }
    if st.multiply { ctx.setBlendMode(inkBlend) }
    if let o = st.opacity { ctx.setAlpha(o) }
    if st.multiply || st.opacity ?? 1 < 1 { rs.mixes = true }
    drawContent(node, rs, ctx)
  }

  private func drawContent(_ node: PlateNode, _ rs: ResolvedStyle, _ ctx: CGContext) {
    switch node {
    case .group(let children, _):
      for child in children { draw(child, rs, ctx) }
    case .path(let d, _):
      shape(path(d), rs, ctx)
    case .circle(let c, let r, _):
      shape(
        CGPath(
          ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r), transform: nil),
        rs, ctx)
    case .ellipse(let c, let rx, let ry, let rotation, _):
      var t = CGAffineTransform(translationX: c.x, y: c.y)
      if let rotation { t = t.rotated(by: rotation * .pi / 180) }
      shape(
        CGPath(ellipseIn: CGRect(x: -rx, y: -ry, width: 2 * rx, height: 2 * ry), transform: &t), rs,
        ctx)
    case .line(let a, let b, _):
      let p = CGMutablePath()
      p.move(to: CGPoint(x: a.x, y: a.y))
      p.addLine(to: CGPoint(x: b.x, y: b.y))
      var rs = rs
      rs.fill = .empty  // a line has no interior
      shape(p, rs, ctx)
    case .rect(let r, _):
      shape(CGPath(rect: r, transform: nil), rs, ctx)
    case .text(let s, let p, _):
      text(s, at: p, rs, ctx)
    }
  }

  private func path(_ d: PathData) -> CGPath {
    let p = CGMutablePath()
    for c in d.commands {
      switch c {
      case .move(let q): p.move(to: CGPoint(x: q.x, y: q.y))
      case .line(let q): p.addLine(to: CGPoint(x: q.x, y: q.y))
      case .close: p.closeSubpath()
      case .dot(let q):
        p.move(to: CGPoint(x: q.x, y: q.y))
        p.addLine(to: CGPoint(x: q.x + 0.01, y: q.y))
      case .ellipse(let c, let rx, let ry):
        p.addEllipse(in: CGRect(x: c.x - rx, y: c.y - ry, width: 2 * rx, height: 2 * ry))
      }
    }
    return p
  }

  /// Fills, then strokes, like SVG's default paint order.
  private func shape(_ p: CGPath, _ rs: ResolvedStyle, _ ctx: CGContext) {
    switch rs.fill {
    case .empty: break
    case .color(let c):
      ctx.setFillColor(cgColor(c, rs.fillOpacity))
      ctx.addPath(p)
      paint(rs, rs.fillOpacity) { ctx.fillPath() }
    case .ref(let id):
      ctx.saveGState()
      ctx.addPath(p)
      ctx.clip()
      if rs.fillOpacity < 1 { ctx.setAlpha(rs.fillOpacity) }
      paintServer(id, bounds: p.boundingBoxOfPath, rs, ctx)
      ctx.restoreGState()
    }
    if case .color(let c) = rs.stroke, rs.strokeWidth > 0 {
      ctx.setStrokeColor(cgColor(c, rs.strokeOpacity))
      ctx.setLineWidth(rs.strokeWidth)
      ctx.setLineJoin(rs.roundJoin ? .round : .miter)
      ctx.setLineCap(rs.roundCap ? .round : .butt)
      ctx.setMiterLimit(4)
      if let dash = rs.dash { ctx.setLineDash(phase: 0, lengths: dash.map { CGFloat($0) }) }
      ctx.addPath(p)
      paint(rs, rs.strokeOpacity) { ctx.strokePath() }
    }
  }

  /// Runs `draw`, one at a time across threads if its paint is translucent or blended (`mixing`).
  private func paint(_ rs: ResolvedStyle, _ opacity: Double, _ draw: () -> Void) {
    if rs.mixes || opacity < 1 {
      Self.mixing.withLock { _ in draw() }
    } else {
      draw()
    }
  }

  private func paintServer(
    _ id: String, bounds: CGRect, _ rs: ResolvedStyle, _ ctx: CGContext
  ) {
    switch defs[id] {
    case .linearGradient(_, let y1, let y2, let stops)?:
      let colors = stops.map { cgColor($0.1, 1) } as CFArray
      let locations = stops.map { CGFloat($0.0) }
      guard let g = CGGradient(colorsSpace: space, colors: colors, locations: locations) else {
        return
      }
      ctx.drawLinearGradient(
        g, start: CGPoint(x: 0, y: y1), end: CGPoint(x: 0, y: y2),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    case .dotPattern(_, let size, let rotation, let radius, let color)?:
      // Pattern space is user space rotated; place the dot grid over the bounds.
      let t = CGAffineTransform(rotationAngle: rotation * .pi / 180)
      let local = bounds.applying(t.inverted())
      let i0 = Int((local.minX / size).rounded(.down)) - 1,
        i1 = Int((local.maxX / size).rounded(.up))
      let j0 = Int((local.minY / size).rounded(.down)) - 1,
        j1 = Int((local.maxY / size).rounded(.up))
      let dots = CGMutablePath()
      for i in i0...i1 {
        for j in j0...j1 {
          let c = CGPoint(x: (Double(i) + 0.5) * size, y: (Double(j) + 0.5) * size).applying(t)
          dots.addEllipse(
            in: CGRect(x: c.x - radius, y: c.y - radius, width: 2 * radius, height: 2 * radius))
        }
      }
      ctx.setFillColor(cgColor(color, 1))
      ctx.addPath(dots)
      paint(rs, rs.fillOpacity) { ctx.fillPath() }
    default:
      break
    }
  }

  private func applyClip(_ id: String, _ ctx: CGContext) {
    guard case .clip(_, let shape)? = defs[id] else { return }
    switch shape {
    case .path(let d): ctx.addPath(path(d))
    case .circle(let c, let r):
      ctx.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
    }
    ctx.clip()
  }

  private func text(_ s: String, at p: P2, _ rs: ResolvedStyle, _ ctx: CGContext) {
    guard case .color(let c) = rs.fill else { return }
    let line = PlateFonts.line(s, face: rs.face, size: rs.fontSize, spacing: rs.letterSpacing)
    let w = CTLineGetTypographicBounds(line, nil, nil, nil)
    let x =
      switch rs.anchor {
      case .start: p.x
      case .middle: p.x - w / 2
      case .end: p.x - w
      }
    ctx.saveGState()
    ctx.setFillColor(cgColor(c, rs.fillOpacity))
    ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
    ctx.textPosition = CGPoint(x: x, y: p.y)
    paint(rs, rs.fillOpacity) { CTLineDraw(line, ctx) }
    ctx.restoreGState()
  }

  // MARK: Isolation and filters

  /// Draws `content` into its own buffer, then composites it: multiplied, faded, and masked by
  /// the grain.
  private func isolated(
    blend: Bool, opacity: Double?, mask: PlateFilter?, _ ctx: CGContext,
    _ content: (CGContext) -> Void
  ) {
    let off = offscreen()
    depth += 1
    off.saveGState()
    off.concatenate(ctx.ctm)
    content(off)
    off.restoreGState()
    depth -= 1
    guard let image = off.makeImage() else { return }
    ctx.saveGState()
    ctx.concatenate(ctx.ctm.inverted())
    if blend { ctx.setBlendMode(inkBlend) }
    if let opacity { ctx.setAlpha(opacity) }
    if let mask {
      ctx.clip(to: device, mask: mask.mask(box: scene.viewBox, width: width, height: height))
    }
    ctx.draw(image, in: device)
    ctx.restoreGState()
  }

  private func offscreen() -> CGContext {
    if depth < offscreens.count {
      let off = offscreens[depth]
      off.clear(device)
      return off
    }
    let off = CGContext.bitmap(
      width: width, height: height, space: space,
      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
        | CGBitmapInfo.byteOrder32Little.rawValue)!
    off.interpolationQuality = .high
    off.setShouldSubpixelPositionFonts(true)
    offscreens.append(off)
    return off
  }

  private func drawPaper(blend: Bool, opacity: Double, _ ctx: CGContext) {
    let (r, g, b) = PlateFilter.paperSpeckle
    ctx.saveGState()
    ctx.concatenate(ctx.ctm.inverted())
    if blend { ctx.setBlendMode(inkBlend) }
    ctx.setAlpha(opacity)
    ctx.clip(
      to: device, mask: PlateFilter.paper.mask(box: scene.viewBox, width: width, height: height))
    ctx.setFillColor(CGColor(colorSpace: space, components: [r, g, b, 1])!)
    ctx.fill(device)
    ctx.restoreGState()
  }

  private func cgColor(_ c: PlateColor, _ alpha: Double) -> CGColor {
    CGColor(
      colorSpace: space,
      components: [CGFloat(c.r) / 255, CGFloat(c.g) / 255, CGFloat(c.b) / 255, CGFloat(alpha)])!
  }
}

/// Presentation attributes after inheritance.
private struct ResolvedStyle {
  var fill: Paint = .color(PlateColor(r: 0, g: 0, b: 0))
  var fillOpacity = 1.0
  var stroke: Paint = .empty
  var strokeWidth = 1.0
  var strokeOpacity = 1.0
  var roundJoin = false
  var roundCap = false
  var dash: [Double]?
  var face: TextFace = .mono
  var fontSize = 16.0
  var letterSpacing = 0.0
  var anchor: TextAnchor = .start
  /// Drawn with a blend mode or faded, by itself or a group around it.
  var mixes = false

  func merged(_ s: PlateStyle) -> ResolvedStyle {
    var r = self
    if let v = s.fill { r.fill = v }
    if let v = s.fillOpacity { r.fillOpacity = v }
    if let v = s.stroke { r.stroke = v }
    if let v = s.strokeWidth { r.strokeWidth = v }
    if let v = s.strokeOpacity { r.strokeOpacity = v }
    if s.roundJoin { r.roundJoin = true }
    if s.roundCap { r.roundCap = true }
    if let v = s.dash { r.dash = v }
    if let v = s.face { r.face = v }
    if let v = s.fontSize { r.fontSize = v }
    if let v = s.letterSpacing { r.letterSpacing = v }
    if let v = s.anchor { r.anchor = v }
    return r
  }
}

extension PlateNode {
  var style: PlateStyle {
    switch self {
    case .path(_, let s), .circle(_, _, let s), .ellipse(_, _, _, _, let s), .line(_, _, let s),
      .rect(_, let s), .text(_, _, let s), .group(_, let s):
      s
    }
  }
}
