import Foundation

// Small math kit shared by the model and the styles. Kept bit-compatible with the JS original
// (same operation order, same seeded generator), so a plate draws the same as the reference.

typealias V3 = SIMD3<Double>
typealias P2 = SIMD2<Double>

let tilt = 0.16
let cosTilt = (1 - tilt * tilt).squareRoot()
let tau = Double.pi * 2
/// The view direction and the one light every shading decision uses.
let viewDir = V3(0, tilt, cosTilt)
let lightDir = norm(V3(-0.55, 0.75, 0.45))

@inline(__always) func clamp(_ v: Double, _ a: Double, _ b: Double) -> Double { max(a, min(b, v)) }
@inline(__always) func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
@inline(__always) func lerp3(_ a: V3, _ b: V3, _ t: Double) -> V3 {
  V3(lerp(a.x, b.x, t), lerp(a.y, b.y, t), lerp(a.z, b.z, t))
}
@inline(__always) func dot(_ a: V3, _ b: V3) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }
@inline(__always) func cross(_ a: V3, _ b: V3) -> V3 {
  V3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}
@inline(__always) func hypot3(_ a: V3) -> Double {
  (a.x * a.x + a.y * a.y + a.z * a.z).squareRoot()
}
@inline(__always) func norm(_ a: V3) -> V3 {
  let l = hypot3(a)
  return a / (l == 0 ? 1 : l)
}
func smoothstep(_ a: Double, _ b: Double, _ x: Double) -> Double {
  let t = clamp((x - a) / (b - a), 0, 1)
  return t * t * (3 - 2 * t)
}
/// JS `Math.round`: halves round toward +∞.
@inline(__always) func jsRound(_ v: Double) -> Double { (v + 0.5).rounded(.down) }

/// mulberry32, the JS original's seeded generator.
struct SeededRandom {
  private var state: UInt32
  init(seed: UInt32) { state = seed }
  mutating func next() -> Double {
    state = state &+ 0x6D2B_79F5
    let s = state
    var t = (s ^ (s >> 15)) &* (1 | s)
    t = (t &+ ((t ^ (t >> 7)) &* (61 | t))) ^ t
    return Double(t ^ (t >> 14)) / 4_294_967_296
  }
}

/// FNV-1a over the first UTF-16 unit of each code point, like the JS `hash`.
func plateHash(_ s: String) -> UInt32 {
  var h: UInt32 = 2_166_136_261
  for scalar in s.unicodeScalars {
    let unit = UInt32(String(scalar).utf16.first ?? 0)
    h ^= unit
    h = h &* 16_777_619
  }
  return h
}

/// An sRGB colour, 8 bits a channel. Written and parsed as `#rrggbb`.
public struct PlateColor: Hashable, Sendable, Codable, CustomStringConvertible {
  public var r: UInt8
  public var g: UInt8
  public var b: UInt8

  public init(r: UInt8, g: UInt8, b: UInt8) {
    self.r = r
    self.g = g
    self.b = b
  }

  /// `#rrggbb` (6 hex digits) or nil.
  public init?(hex: String) {
    var s = Substring(hex)
    if s.hasPrefix("#") { s = s.dropFirst() }
    guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
    self.init(r: UInt8(v >> 16 & 0xFF), g: UInt8(v >> 8 & 0xFF), b: UInt8(v & 0xFF))
  }

  init(_ hex: String) { self = PlateColor(hex: hex)! }

  /// Rounds (JS `Math.round`) and clamps each channel.
  init(rounding c: SIMD3<Double>) {
    func ch(_ v: Double) -> UInt8 { UInt8(clamp(jsRound(v), 0, 255)) }
    self.init(r: ch(c.x), g: ch(c.y), b: ch(c.z))
  }

  var vector: SIMD3<Double> { .init(Double(r), Double(g), Double(b)) }
  public var hex: String {
    let v = UInt32(r) << 16 | UInt32(g) << 8 | UInt32(b)
    let s = String(v, radix: 16)
    return "#" + String(repeating: "0", count: 6 - s.count) + s
  }
  public var description: String { hex }

  /// Linear blend toward `other`, rounded like the JS `mix`.
  func mix(_ other: PlateColor, _ t: Double) -> PlateColor {
    let a = vector, b = other.vector
    return PlateColor(rounding: .init(lerp(a.x, b.x, t), lerp(a.y, b.y, t), lerp(a.z, b.z, t)))
  }

  #if !hasFeature(Embedded)  // no Codable in the website's build (Packages/PlateWasm)
  public init(from decoder: any Decoder) throws {
    let s = try decoder.singleValueContainer().decode(String.self)
    guard let c = PlateColor(hex: s) else {
      throw DecodingError.dataCorrupted(
        .init(codingPath: decoder.codingPath, debugDescription: "expected #rrggbb, got \(s)"))
    }
    self = c
  }

  public func encode(to encoder: any Encoder) throws {
    var c = encoder.singleValueContainer()
    try c.encode(hex)
  }
  #endif
}

/// Stable sort (JS `Array.prototype.sort` is stable; Swift's isn't documented to be).
extension Array {
  func stableSorted(by key: (Element) -> Double) -> [Element] {
    enumerated().map { (key($0.element), $0.offset, $0.element) }
      .sorted { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1 < $1.1 }
      .map { $0.2 }
  }
}
