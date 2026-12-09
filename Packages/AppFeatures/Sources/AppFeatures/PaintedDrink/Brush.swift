import SwiftUI
import UIKit

// Brushwork for the layered 2.5D drinks (#46 spike). Every surface is filled with stamps of real
// painted strokes (Resources/Brushes, cut from one Codex-generated sheet: see
// tools/brushes/README.md), tinted per stroke. Strokes are laid in a seeded, deterministic order
// so a drink paints the same way every time.

/// Small deterministic RNG (SplitMix64), so every drink paints identically on every run.
struct PaintRNG {
  private var state: UInt64

  init(seed: UInt64, salt: UInt64 = 0) { state = seed ^ (salt &* 0x9E37_79B9_7F4A_7C15) }

  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }

  /// Uniform in 0..<1.
  mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
  mutating func range(_ r: ClosedRange<Double>) -> Double {
    r.lowerBound + unit() * (r.upperBound - r.lowerBound)
  }
  /// Uniform in -1...1.
  mutating func signed() -> Double { unit() * 2 - 1 }
  mutating func pick(_ n: Int) -> Int { Int(next() % UInt64(n)) }
}

extension RGBA {
  func mixed(_ other: RGBA, _ t: Double) -> RGBA {
    RGBA(
      red: red + (other.red - red) * t, green: green + (other.green - green) * t,
      blue: blue + (other.blue - blue) * t, alpha: alpha + (other.alpha - alpha) * t)
  }

  func scaled(_ v: Double) -> RGBA {
    RGBA(red: min(1, red * v), green: min(1, green * v), blue: min(1, blue * v), alpha: alpha)
  }

  /// Pushes the color away from its own gray (s > 1 saturates).
  func saturated(_ s: Double) -> RGBA {
    let gray = red * 0.3 + green * 0.59 + blue * 0.11
    func c(_ x: Double) -> Double { min(1, max(0, gray + (x - gray) * s)) }
    return RGBA(red: c(red), green: c(green), blue: c(blue), alpha: alpha)
  }
}

/// The painted stroke stamps: white with alpha, the loaded end on the left, the dry tail on the
/// right. 1, 4: thick and opaque. 2, 5: dry-brush. 3, 6: tapered at both ends.
enum BrushStamps {
  @MainActor static let images: [Image] = (1...6).map { i in
    let url = Bundle.module.url(forResource: "brush\(i)", withExtension: "png")
    let image = url.flatMap { UIImage(contentsOfFile: $0.path) } ?? UIImage()
    return Image(uiImage: image).renderingMode(.template).interpolation(.medium)
  }
  static let opaque = [0, 3]
  static let dry = [1, 4]
  static let tapered = [2, 5]
  static let any = [0, 1, 2, 3, 4, 5]
}

/// A `GraphicsContext` plus the stroke stamps, resolved once per canvas.
struct Painter {
  var context: GraphicsContext
  let stamps: [GraphicsContext.ResolvedImage]

  @MainActor init(_ context: GraphicsContext) {
    self.context = context
    stamps = BrushStamps.images.map { context.resolve($0) }
  }

  init(context: GraphicsContext, stamps: [GraphicsContext.ResolvedImage]) {
    self.context = context
    self.stamps = stamps
  }

  /// Scale of filled strokes relative to what each painter asks for.
  static let grain: CGFloat = 0.55

  /// One stroke from `a` to `b`, `width` wide, using stamp `stamp` (an index into BrushStamps).
  func stroke(
    _ a: CGPoint, _ b: CGPoint, width: CGFloat, color: RGBA, opacity: Double = 1,
    stamp: Int = 0, in ctx: GraphicsContext? = nil
  ) {
    var c = ctx ?? context
    let dx = b.x - a.x
    let dy = b.y - a.y
    let length = max(1, hypot(dx, dy))
    c.translateBy(x: a.x, y: a.y)
    c.rotate(by: .radians(atan2(dy, dx)))
    c.opacity *= opacity * color.alpha
    var image = stamps[stamp % stamps.count]
    image.shading = .color(Color(.sRGB, red: color.red, green: color.green, blue: color.blue))
    c.draw(image, in: CGRect(x: 0, y: -width / 2, width: length, height: width))
  }

  /// A stroke centered on `center`, `length` long at `angle`.
  func dab(
    at center: CGPoint, length: CGFloat, width: CGFloat, angle: Double, color: RGBA,
    opacity: Double = 1, stamp: Int, in ctx: GraphicsContext? = nil
  ) {
    let dx = cos(angle) * length / 2
    let dy = sin(angle) * length / 2
    stroke(
      CGPoint(x: center.x - dx, y: center.y - dy), CGPoint(x: center.x + dx, y: center.y + dy),
      width: width, color: color, opacity: opacity, stamp: stamp, in: ctx)
  }

  /// Strokes laid along a polyline (each segment overlapping the next), for rims and highlights.
  func strokeAlong(
    _ points: [CGPoint], width: (Double) -> CGFloat, color: (Double) -> RGBA,
    opacity: (Double) -> Double = { _ in 1 }, stamps: [Int] = BrushStamps.tapered,
    overlap: CGFloat = 1.6, rng: inout PaintRNG
  ) {
    guard points.count > 1 else { return }
    for i in 0..<(points.count - 1) {
      let t = Double(i) / Double(points.count - 1)
      let a = points[i]
      let b = points[i + 1]
      let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
      let angle = atan2(b.y - a.y, b.x - a.x)
      dab(
        at: mid, length: hypot(b.x - a.x, b.y - a.y) * overlap, width: width(t),
        angle: angle + rng.signed() * 0.03, color: color(t), opacity: opacity(t),
        stamp: stamps[rng.pick(stamps.count)])
    }
  }

  /// Fills `region` with strokes on a jittered grid. `shade` picks each stroke's color and
  /// opacity from where it lands (nil skips it); strokes run at `angle` (radians).
  func fill(
    _ region: Path, spacing: CGFloat, length: CGFloat, width: CGFloat, angle: Double,
    angleJitter: Double = 0.12, stamps: [Int] = BrushStamps.any, clip: Bool = true,
    rng: inout PaintRNG, shade: (CGPoint, inout PaintRNG) -> (RGBA, Double)?
  ) {
    // Finer, denser strokes than the callers ask for: the oil-on-canvas texture of the
    // illustrated drinks (Steven's set), where no single stroke reads as a block.
    let spacing = spacing * Self.grain
    let length = length * Self.grain
    let width = width * Self.grain
    var c = context
    if clip { c.clip(to: region) }
    let box = region.boundingRect.insetBy(dx: -length / 2, dy: -width)
    // Grid aligned with the stroke direction, so rows of strokes read as deliberate passes.
    let cosA = cos(angle)
    let sinA = sin(angle)
    let center = CGPoint(x: box.midX, y: box.midY)
    let reach = hypot(box.width, box.height) / 2
    var v = -reach
    var row = 0
    while v <= reach {
      var u = -reach + (row.isMultiple(of: 2) ? 0 : length * 0.45)
      while u <= reach {
        let ju = u + CGFloat(rng.signed()) * length * 0.45
        let jv = v + CGFloat(rng.signed()) * spacing * 0.6
        let p = CGPoint(x: center.x + ju * cosA - jv * sinA, y: center.y + ju * sinA + jv * cosA)
        if box.contains(p), let (color, opacity) = shade(p, &rng) {
          dab(
            at: p, length: length * rng.range(0.75...1.2), width: width * rng.range(0.8...1.2),
            angle: angle + rng.signed() * angleJitter, color: color, opacity: opacity,
            stamp: stamps[rng.pick(stamps.count)], in: c)
        }
        u += length * 0.55
      }
      v += spacing
      row += 1
    }
  }
}

/// Splits a continuous light value into 2–3 flat tones with a per-stroke wobble at the borders,
/// so tone changes read as stroke edges, not gradients.
func band(_ light: Double, _ thresholds: [Double], wobble: Double, rng: inout PaintRNG) -> Int {
  let l = light + rng.signed() * wobble
  return thresholds.filter { l > $0 }.count
}
