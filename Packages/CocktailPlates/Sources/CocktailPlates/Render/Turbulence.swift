import CoreGraphics
import Foundation
import Synchronization

/// SVG `feTurbulence type="fractalNoise"`, alpha channel: the reference algorithm from the SVG
/// 1.1 spec (what browsers implement), so the riso grain matches the original plates.
struct Turbulence {
  private(set) var lattice = [Int32](repeating: 0, count: 514)
  private(set) var gradient = [SIMD2<Double>](repeating: .zero, count: 514)

  init(seed: Int) {
    let m = 2_147_483_647, a = 16807, q = 127_773, r = 2836
    var s = seed
    if s <= 0 { s = -(s % (m - 1)) + 1 }
    if s > m - 1 { s = m - 1 }
    func random() -> Int {
      var v = a * (s % q) - r * (s / q)
      if v <= 0 { v += m }
      s = v
      return v
    }
    // All four channels are generated, as the spec does, so the alpha lattice (channel 3) comes
    // from the same random sequence.
    var alpha = [SIMD2<Double>](repeating: .zero, count: 256)
    for k in 0..<4 {
      for i in 0..<256 {
        lattice[i] = Int32(i)
        var g = SIMD2<Double>(
          Double(random() % 512 - 256) / 256, Double(random() % 512 - 256) / 256)
        let len = (g.x * g.x + g.y * g.y).squareRoot()
        if len > 0 { g /= len }
        if k == 3 { alpha[i] = g }
      }
    }
    var i = 255
    while i > 0 {
      let k = lattice[i], j = random() % 256
      lattice[i] = lattice[j]
      lattice[j] = k
      i -= 1
    }
    for i in 0..<258 {
      lattice[256 + i] = lattice[i]
      gradient[i] = alpha[i % 256]
      gradient[256 + i] = alpha[i % 256]
    }
  }

  @inline(__always) private func noise2(_ x: Double, _ y: Double) -> Double {
    let tx = x + 4096, ty = y + 4096
    let ix = Int(tx), iy = Int(ty)
    let bx0 = ix & 255, bx1 = (bx0 + 1) & 255, by0 = iy & 255, by1 = (by0 + 1) & 255
    let rx0 = tx - Double(ix), rx1 = rx0 - 1, ry0 = ty - Double(iy), ry1 = ry0 - 1
    return lattice.withUnsafeBufferPointer { l in
      gradient.withUnsafeBufferPointer { g in
        let i = Int(l[bx0]), j = Int(l[bx1])
        let b00 = Int(l[i + by0]), b10 = Int(l[j + by0]), b01 = Int(l[i + by1]),
          b11 = Int(l[j + by1])
        let sx = rx0 * rx0 * (3 - 2 * rx0), sy = ry0 * ry0 * (3 - 2 * ry0)
        var u = rx0 * g[b00].x + ry0 * g[b00].y, v = rx1 * g[b10].x + ry0 * g[b10].y
        let a = u + sx * (v - u)
        u = rx0 * g[b01].x + ry1 * g[b01].y
        v = rx1 * g[b11].x + ry1 * g[b11].y
        let b = u + sx * (v - u)
        return a + sy * (b - a)
      }
    }
  }

  /// Fractal noise in 0…1 at a point in user space.
  @inline(__always) func value(_ x: Double, _ y: Double, frequency: Double, octaves: Int) -> Double
  {
    var sum = 0.0, vx = x * frequency, vy = y * frequency, ratio = 1.0
    for _ in 0..<octaves {
      sum += noise2(vx, vy) / ratio
      vx *= 2
      vy *= 2
      ratio *= 2
    }
    return clamp((sum + 1) / 2, 0, 1)
  }
}

extension PlateFilter {
  var seed: Int { self != .paper ? 4 : 9 }
  var frequency: Double { self != .paper ? 1.25 : 0.7 }
  var octaves: Int { self != .paper ? 2 : 3 }
  /// The filter's colour matrix on the noise's alpha: `scale * a + bias`.
  var alphaScale: Double {
    if case .ink(let scale, _) = self { return scale }
    return 2.2
  }
  var alphaBias: Double {
    if case .ink(_, let bias) = self { return bias }
    return -1.05
  }
  @inline(__always) private func alpha(_ a: Double) -> Double { alphaScale * a + alphaBias }

  /// The filter's turbulence tables (seeded once each).
  var turbulence: Turbulence {
    Self.generators.withLock { cache in
      if let g = cache[seed] { return g }
      let g = Turbulence(seed: seed)
      cache[seed] = g
      return g
    }
  }

  private static let generators = Mutex<[Int: Turbulence]>([:])
  private static let masks = Mutex<(images: [MaskKey: CGImage], order: [MaskKey])>(([:], []))

  private struct MaskKey: Hashable {
    var filter: PlateFilter
    var box: [Double]
    var width: Int
    var height: Int
  }

  /// The filter's alpha over `box` (user space) at `width`×`height` pixels, as a gray mask (white
  /// keeps). Computed on the GPU (`GPUNoise`) when there is one. Full cards share one viewBox, so
  /// a mask is computed once per size and reused.
  func mask(box: CGRect, width: Int, height: Int) -> CGImage {
    let key = MaskKey(
      filter: self, box: [box.minX, box.minY, box.width, box.height], width: width, height: height)
    if let hit = Self.masks.withLock({ $0.images[key] }) { return hit }
    let bytes = maskBytes(box: box, width: width, height: height)
    let image = Self.grayImage(bytes, width: width, height: height)
    Self.masks.withLock { store in
      if store.images.updateValue(image, forKey: key) == nil { store.order.append(key) }
      // A handful of sizes are in use at a time (card thumbnails, the detail hero).
      while store.order.count > 12 { store.images[store.order.removeFirst()] = nil }
    }
    return image
  }

  /// The mask's bytes, one a pixel, rows top to bottom: on the GPU when there is one.
  func maskBytes(box: CGRect, width: Int, height: Int) -> [UInt8] {
    GPUNoise.shared?.mask(self, box: box, width: width, height: height)
      ?? cpuMask(box: box, width: width, height: height)
  }

  /// The mask's bytes, computed on the CPU: the reference the GPU version is tested against.
  func cpuMask(box: CGRect, width: Int, height: Int) -> [UInt8] {
    let gen = turbulence
    var bytes = [UInt8](repeating: 0, count: width * height)
    let sx = box.width / Double(width), sy = box.height / Double(height)
    let f = frequency, n = octaves
    bytes.withUnsafeMutableBufferPointer { buf in
      for row in 0..<height {
        let y = box.minY + (Double(row) + 0.5) * sy
        let base = row * width
        for col in 0..<width {
          let x = box.minX + (Double(col) + 0.5) * sx
          let a = clamp(alpha(gen.value(x, y, frequency: f, octaves: n)), 0, 1)
          buf[base + col] = UInt8(a * 255 + 0.5)
        }
      }
    }
    return bytes
  }

  private static func grayImage(_ bytes: [UInt8], width: Int, height: Int) -> CGImage {
    let provider = CGDataProvider(data: Data(bytes) as CFData)!
    return CGImage(
      width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: 0),
      provider: provider,
      decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
  }

  /// The paper filter's colour: (.35, .3, .25) in linear RGB, as sRGB.
  static let paperSpeckle: (Double, Double, Double) = {
    func srgb(_ c: Double) -> Double {
      c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055
    }
    return (srgb(0.35), srgb(0.3), srgb(0.25))
  }()
}
