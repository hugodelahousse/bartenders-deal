// SVGWriter's path text, written as bytes. Same characters as `SVGWriter.pathData`; building it
// from interpolated strings was most of the time a drawing takes (js/profile.mjs).

nonisolated(unsafe) var screenInk = false

func fastPathData(_ commands: [PathCommand]) -> String {
  String(unsafeUninitializedCapacity: commands.count * 100) { buffer in
    var n = 0
    func put(_ c: UInt8) {
      buffer[n] = c
      n += 1
    }
    /// Two decimals, as `SVGWriter.f2`.
    func number(_ v: Double) {
      let r = (abs(v) * 100).rounded() / 100
      let whole = Int(r), frac = Int(((r - Double(whole)) * 100).rounded())
      if v < 0 && r != 0 { put(45) }
      var digits: (UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8) =
        (48, 0, 0, 0, 0, 0, 0, 0, 0, 0)
      var w = whole, k = 0
      withUnsafeMutableBytes(of: &digits) { d in
        while w > 0 {
          d[k] = UInt8(48 + w % 10)
          w /= 10
          k += 1
        }
        for i in (0..<max(k, 1)).reversed() { put(d[i]) }
      }
      put(46)
      put(UInt8(48 + frac / 10))
      put(UInt8(48 + frac % 10))
    }
    func pair(_ a: Double, _ b: Double) {
      number(a)
      put(32)
      number(b)
    }
    func text(_ s: StaticString) {
      for i in 0..<s.utf8CodeUnitCount { put(s.utf8Start[i]) }
    }
    for c in commands {
      switch c {
      case .move(let p):
        put(77)
        pair(p.x, p.y)
      case .line(let p):
        put(76)
        pair(p.x, p.y)
      case .close: put(90)
      case .dot(let p):
        put(77)
        pair(p.x, p.y)
        text("h.01")
      case .ellipse(let c, let rx, let ry):
        put(77)
        pair(c.x - rx, c.y)
        for d in [2 * rx, -2 * rx] {
          put(97)
          pair(rx, ry)
          text(" 0 1 0 ")
          number(d)
          text(" 0")
        }
      }
    }
    return n
  }
}
