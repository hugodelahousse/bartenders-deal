import Foundation

/// A `PlateScene` as 32-bit words for the rasteriser (`fast/src/scene.rs` reads it back): no SVG
/// text to write and parse between the two. Numbers are Floats, colours 0xRRGGBB, references are
/// the def's index.
struct SceneBytes {
  private(set) var words: [UInt32] = []
  private var defs: [String] = []

  static let version: UInt32 = 1

  init(_ scene: PlateScene) {
    words.reserveCapacity(32 * 1024)
    let vb = scene.viewBox
    word(Self.version)
    word((scene.screen ? 1 : 0) | (scene.isClear ? 2 : 0) | (scene.fade == nil ? 0 : 4))
    put(vb.minX, vb.minY, vb.width, vb.height)
    if let fade = scene.fade {
      put(fade.from, fade.to)
      put(fade.color)
    }
    word(UInt32(scene.defs.count))
    for d in scene.defs { def(d) }
    for n in scene.nodes { node(n) }
    word(0)
  }

  private mutating func word(_ w: UInt32) { words.append(w) }
  private mutating func put(_ v: Double) { words.append(Float(v).bitPattern) }
  private mutating func put(_ a: Double, _ b: Double) {
    put(a)
    put(b)
  }
  private mutating func put(_ a: Double, _ b: Double, _ c: Double, _ d: Double) {
    put(a, b)
    put(c, d)
  }
  private mutating func put(_ c: PlateColor) {
    word(UInt32(c.r) << 16 | UInt32(c.g) << 8 | UInt32(c.b))
  }

  private mutating func def(_ d: PlateDef) {
    switch d {
    case .clip(let id, let shape):
      defs.append(id)
      word(1)
      switch shape {
      case .path(let p): path(p)
      case .circle(let c, let r):
        var p = PathData()
        p.addEllipse(c, r, r)
        path(p)
      }
    case .linearGradient(let id, let y1, let y2, let stops):
      defs.append(id)
      word(2)
      put(y1, y2)
      word(UInt32(stops.count))
      for (u, c) in stops {
        put(u)
        put(c)
      }
    case .dotPattern(let id, let size, let rotation, let radius, let color):
      defs.append(id)
      word(3)
      put(size, rotation)
      put(radius)
      put(color)
    case .filter(let id, .ink(let scale, let bias)):
      defs.append(id)
      word(4)
      put(scale, bias)
    case .filter(let id, .paper):
      defs.append(id)
      word(5)
    }
  }

  private mutating func node(_ n: PlateNode) {
    switch n {
    case .path(let d, let s):
      word(1)
      style(s)
      path(d)
    case .circle(let c, let r, let s): ellipse(c, r, r, nil, s)
    case .ellipse(let c, let rx, let ry, let rotation, let s): ellipse(c, rx, ry, rotation, s)
    case .line(let a, let b, let s):
      word(1)
      style(s)
      path(PathData([a, b]))
    case .rect(let r, let s):
      word(1)
      style(s)
      path(
        PathData(
          [
            P2(r.minX, r.minY), P2(r.maxX, r.minY), P2(r.maxX, r.maxY), P2(r.minX, r.maxY),
          ], closed: true))
    case .text: word(4)  // not drawn yet: the reader refuses it
    case .group(let children, let s):
      word(2)
      style(s)
      for c in children { node(c) }
      word(3)
    }
  }

  private mutating func ellipse(
    _ c: P2, _ rx: Double, _ ry: Double, _ rotation: Double?, _ s: PlateStyle
  ) {
    word(5)
    style(s)
    put(c.x, c.y, rx, ry)
    put(rotation ?? 0)
  }

  /// Runs: a kind in the low 3 bits, a point count above it. A move starts a run of lines.
  private mutating func path(_ d: PathData) {
    let start = words.count
    word(0)  // the path's length in words, once it's known
    var run = -1
    for c in d.commands {
      switch c {
      case .move(let p):
        run = words.count
        word(1 << 3 | 1)
        put(p.x, p.y)
      case .line(let p):
        if run >= 0 {
          words[run] += 1 << 3
        } else {
          run = words.count
          word(1 << 3 | 2)
        }
        put(p.x, p.y)
      case .close:
        run = -1
        word(3)
      case .dot(let p):
        run = -1
        word(4)
        put(p.x, p.y)
      case .ellipse(let c, let rx, let ry):
        run = -1
        word(5)
        put(c.x, c.y, rx, ry)
      }
    }
    words[start] = UInt32(words.count - start - 1)
  }

  private mutating func paint(_ p: Paint) {
    switch p {
    case .empty: word(1 << 24)
    case .color(let c): put(c)
    case .ref(let id):
      var index = defs.count
      for (i, d) in defs.enumerated() where d == id { index = i }
      word(2 << 24 | UInt32(index))
    }
  }

  /// A word of flags, then the values it says are there, in order.
  private mutating func style(_ s: PlateStyle) {
    var flags: UInt32 = 0
    if s.fill != nil { flags |= 1 }
    if s.fillOpacity != nil { flags |= 2 }
    if s.stroke != nil { flags |= 4 }
    if s.strokeWidth != nil { flags |= 8 }
    if s.strokeOpacity != nil { flags |= 16 }
    if s.roundJoin { flags |= 32 }
    if s.roundCap { flags |= 64 }
    if s.dash != nil { flags |= 128 }
    if s.opacity != nil { flags |= 256 }
    if s.multiply { flags |= 512 }
    if s.filter != nil { flags |= 1024 }
    if s.clip != nil { flags |= 2048 }
    if s.offset != nil { flags |= 4096 }
    word(flags)
    if let v = s.fill { paint(v) }
    if let v = s.fillOpacity { put(v) }
    if let v = s.stroke { paint(v) }
    if let v = s.strokeWidth { put(v) }
    if let v = s.strokeOpacity { put(v) }
    if let v = s.dash {
      word(UInt32(v.count))
      for d in v { put(d) }
    }
    if let v = s.opacity { put(v) }
    if let v = s.filter { paint(.ref(v)) }
    if let v = s.clip { paint(.ref(v)) }
    if let v = s.offset { put(v.x, v.y) }
  }
}
