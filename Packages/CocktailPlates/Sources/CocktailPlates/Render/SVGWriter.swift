import CoreGraphics
import Foundation

/// Writes a `PlateScene` as SVG 1.1, in the same shape the JS original produced. Used to export a
/// plate and to check the port against the original. The fonts are referenced by family, not
/// embedded.
enum SVGWriter {
  static func svg(_ scene: PlateScene) -> String {
    var o = ""
    o.reserveCapacity(64 * 1024)
    let vb = scene.viewBox
    o += "<svg viewBox=\"\(f2(vb.minX)) \(f2(vb.minY)) \(f2(vb.width)) \(f2(vb.height))\""
    o += " xmlns=\"http://www.w3.org/2000/svg\"><defs>"
    for d in scene.defs { def(d, &o) }
    if let fade = scene.fade {
      o += "<linearGradient id=\"fade\" gradientUnits=\"userSpaceOnUse\" x1=\"0\" x2=\"0\""
      o += " y1=\"\(f2(fade.from))\" y2=\"\(f2(fade.to))\">"
      o += "<stop offset=\"0\" stop-color=\"\(fade.color)\" stop-opacity=\"0\"/>"
      o += "<stop offset=\"1\" stop-color=\"\(fade.color)\"/></linearGradient>"
    }
    o += "</defs>"
    for n in scene.nodes { node(n, &o) }
    if let fade = scene.fade {
      o += "<rect x=\"\(f2(vb.minX))\" y=\"\(f2(fade.from))\" width=\"\(f2(vb.width))\""
      o += " height=\"\(f2(vb.maxY - fade.from))\" fill=\"url(#fade)\"/>"
    }
    o += "</svg>"
    return scene.screen
      ? o.replacingOccurrences(of: "mix-blend-mode:multiply", with: "mix-blend-mode:screen") : o
  }

  private static func def(_ d: PlateDef, _ o: inout String) {
    switch d {
    case .clip(let id, .path(let p)):
      o += "<clipPath id=\"\(id)\"><path d=\"\(pathData(p))\"/></clipPath>"
    case .clip(let id, .circle(let c, let r)):
      o +=
        "<clipPath id=\"\(id)\"><circle cx=\"\(f2(c.x))\" cy=\"\(f2(c.y))\" r=\"\(f2(r))\"/></clipPath>"
    case .linearGradient(let id, let y1, let y2, let stops):
      o += "<linearGradient id=\"\(id)\" gradientUnits=\"userSpaceOnUse\" x1=\"0\" x2=\"0\""
      o += " y1=\"\(f2(y1))\" y2=\"\(f2(y2))\">"
      for (u, c) in stops { o += "<stop offset=\"\(num(u))\" stop-color=\"\(c.hex)\"/>" }
      o += "</linearGradient>"
    case .dotPattern(let id, let size, let rotation, let radius, let color):
      o +=
        "<pattern id=\"\(id)\" width=\"\(num(size))\" height=\"\(num(size))\" patternUnits=\"userSpaceOnUse\""
      o +=
        " patternTransform=\"rotate(\(num(rotation)))\"><circle cx=\"\(num(size / 2))\" cy=\"\(num(size / 2))\""
      o += " r=\"\(num(radius))\" fill=\"\(color.hex)\"/></pattern>"
    case .filter(let id, .ink(let scale, let bias)):
      o += "<filter id=\"\(id)\" x=\"0\" y=\"0\" width=\"100%\" height=\"100%\">"
      o +=
        "<feTurbulence type=\"fractalNoise\" baseFrequency=\"1.25\" numOctaves=\"2\" seed=\"4\" result=\"n\"/>"
      o +=
        "<feColorMatrix in=\"n\" type=\"matrix\" values=\"0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 \(num(scale)) 0 0 0 \(num(bias))\" result=\"a\"/>"
      o += "<feComposite in=\"SourceGraphic\" in2=\"a\" operator=\"in\"/></filter>"
    case .filter(let id, .paper):
      o += "<filter id=\"\(id)\" x=\"0\" y=\"0\" width=\"100%\" height=\"100%\">"
      o +=
        "<feTurbulence type=\"fractalNoise\" baseFrequency=\".7\" numOctaves=\"3\" seed=\"9\" result=\"n\"/>"
      o +=
        "<feColorMatrix in=\"n\" type=\"matrix\" values=\"0 0 0 0 .35 0 0 0 0 .3 0 0 0 0 .25 2.2 0 0 0 -1.05\"/></filter>"
    }
  }

  private static func node(_ n: PlateNode, _ o: inout String) {
    switch n {
    case .path(let d, let s):
      o += "<path d=\"\(pathData(d))\"\(attrs(s))/>"
    case .circle(let c, let r, let s):
      o += "<circle cx=\"\(f2(c.x))\" cy=\"\(f2(c.y))\" r=\"\(f2(r))\"\(attrs(s))/>"
    case .ellipse(let c, let rx, let ry, let rotation, let s):
      var t = ""
      if let rotation { t = " transform=\"rotate(\(num(rotation)) \(f2(c.x)) \(f2(c.y)))\"" }
      o +=
        "<ellipse cx=\"\(f2(c.x))\" cy=\"\(f2(c.y))\" rx=\"\(f2(rx))\" ry=\"\(f2(ry))\"\(t)\(attrs(s))/>"
    case .line(let a, let b, let s):
      o +=
        "<line x1=\"\(f2(a.x))\" y1=\"\(f2(a.y))\" x2=\"\(f2(b.x))\" y2=\"\(f2(b.y))\"\(attrs(s))/>"
    case .rect(let r, let s):
      o +=
        "<rect x=\"\(num(r.minX))\" y=\"\(f2(r.minY))\" width=\"\(num(r.width))\" height=\"\(num(r.height))\"\(attrs(s))/>"
    case .text(let t, let p, let s):
      o += "<text x=\"\(num(p.x))\" y=\"\(f2(p.y))\"\(attrs(s))>\(escape(t))</text>"
    case .group(let children, let s):
      o += "<g\(attrs(s))>"
      for c in children { node(c, &o) }
      o += "</g>"
    }
  }

  private static func attrs(_ s: PlateStyle) -> String {
    var o = ""
    func paint(_ p: Paint) -> String {
      switch p {
      case .empty: "none"
      case .color(let c): c.hex
      case .ref(let id): "url(#\(id))"
      }
    }
    if let v = s.fill { o += " fill=\"\(paint(v))\"" }
    if let v = s.fillOpacity { o += " fill-opacity=\"\(f2(v))\"" }
    if let v = s.stroke { o += " stroke=\"\(paint(v))\"" }
    if let v = s.strokeWidth { o += " stroke-width=\"\(f2(v))\"" }
    if let v = s.strokeOpacity { o += " stroke-opacity=\"\(f2(v))\"" }
    if s.roundJoin { o += " stroke-linejoin=\"round\"" }
    if s.roundCap { o += " stroke-linecap=\"round\"" }
    if let v = s.dash { o += " stroke-dasharray=\"\(v.map(num).joined(separator: " "))\"" }
    switch s.face {
    case .mono?: o += " font-family=\"IBM Plex Mono\""
    case .serifItalic?:
      o += " font-family=\"Cormorant Garamond\" font-style=\"italic\" font-weight=\"500\""
    case .condensed?: o += " font-family=\"Big Shoulders Display\" font-weight=\"800\""
    case nil: break
    }
    if let v = s.fontSize { o += " font-size=\"\(f2(v))\"" }
    if let v = s.letterSpacing { o += " letter-spacing=\"\(num(v))\"" }
    switch s.anchor {
    case .middle?: o += " text-anchor=\"middle\""
    case .end?: o += " text-anchor=\"end\""
    case .start?, nil: break
    }
    if let v = s.opacity { o += " opacity=\"\(num(v))\"" }
    if s.multiply { o += " style=\"mix-blend-mode:multiply\"" }
    if let v = s.filter { o += " filter=\"url(#\(v))\"" }
    if let v = s.clip { o += " clip-path=\"url(#\(v))\"" }
    if let v = s.offset { o += " transform=\"translate(\(num(v.x)) \(num(v.y)))\"" }
    return o
  }

  static func pathData(_ d: PathData) -> String {
    var o = ""
    o.reserveCapacity(d.commands.count * 14)
    for c in d.commands {
      switch c {
      case .move(let p): o += "M\(f2(p.x)) \(f2(p.y))"
      case .line(let p): o += "L\(f2(p.x)) \(f2(p.y))"
      case .close: o += "Z"
      case .dot(let p): o += "M\(f2(p.x)) \(f2(p.y))h.01"
      case .ellipse(let c, let rx, let ry):
        o += "M\(f2(c.x - rx)) \(f2(c.y))a\(f2(rx)) \(f2(ry)) 0 1 0 \(f2(2 * rx)) 0"
        o += "a\(f2(rx)) \(f2(ry)) 0 1 0 \(f2(-2 * rx)) 0"
      }
    }
    return o
  }

  /// Two decimals, like the JS `toFixed(2)`.
  static func f2(_ v: Double) -> String {
    let r = (abs(v) * 100).rounded() / 100
    let whole = Int(r), frac = Int(((r - Double(whole)) * 100).rounded())
    let digits = frac < 10 ? "0\(frac)" : "\(frac)"
    return (v < 0 && r != 0 ? "-" : "") + "\(whole).\(digits)"
  }

  static func f2(_ v: CGFloat) -> String { f2(Double(v)) }

  /// A plain number: "0.75", "1".
  static func num(_ v: Double) -> String {
    v == v.rounded() && abs(v) < 1e15 ? String(Int(v)) : String(v)
  }

  static func num(_ v: CGFloat) -> String { num(Double(v)) }

  private static func escape(_ s: String) -> String {
    var o = ""
    for ch in s.unicodeScalars {
      switch ch {
      case "&", "<", ">", "\"", "'": o += "&#\(ch.value);"
      default: o.unicodeScalars.append(ch)
      }
    }
    return o
  }
}
