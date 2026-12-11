import CoreGraphics

/// Keys a plate's dark ground out of its image, leaving the drink whole and opaque.
///
/// Keying by brightness alone (`CatalogArtRenderer.transparent`) makes a drink as see-through as
/// it is dark: a glass's faint body and a deep red liquid let whatever is behind show through,
/// which reads wrong when drinks overlap. Here only the ground *around* the drink is keyed: dark
/// pixels connected to the image's edge. Everything the glass encloses stays opaque.
///
/// Gaps in a stippled outline would let that fill leak into the glass, so the drawing is first
/// thickened by a few pixels to close them. The ground that thickening covers stays opaque too: a
/// hairline of the ground colour around the drink, like a knock-out in print. Outside it, pixels
/// keep brightness as alpha, so soft stipple at the edge still fades into whatever is behind.
enum GroundKey {
  /// Brightness (max channel, 0…255) at or above which a pixel is ink.
  static let inkThreshold: UInt8 = 14

  static func knockOut(_ image: CGImage) -> CGImage? {
    let w = image.width, h = image.height
    guard w > 2, h > 2,
      let ctx = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
          | CGBitmapInfo.byteOrder32Little.rawValue),
      let data = ctx.data
    else { return nil }
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    let px = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
    let count = w * h

    // Brightness, and ink thickened by `radius` (a square max filter, in two passes).
    var brightness = [UInt8](repeating: 0, count: count)
    for i in 0..<count {
      brightness[i] = max(px[i * 4], px[i * 4 + 1], px[i * 4 + 2])
    }
    let radius = max(2, w / 160)
    let ink = brightness.map { $0 >= inkThreshold }
    let thick = dilate(
      dilate(ink, w: w, h: h, radius: radius, horizontal: true),
      w: w, h: h, radius: radius, horizontal: false)

    // The ground: non-ink pixels reachable from the edge.
    var outside = [Bool](repeating: false, count: count)
    var stack: [Int] = []
    stack.reserveCapacity(w * 4)
    func seed(_ i: Int) {
      if !thick[i] && !outside[i] {
        outside[i] = true
        stack.append(i)
      }
    }
    for x in 0..<w {
      seed(x)
      seed((h - 1) * w + x)
    }
    for y in 0..<h {
      seed(y * w)
      seed(y * w + w - 1)
    }
    while let i = stack.popLast() {
      let x = i % w
      if x > 0 { seed(i - 1) }
      if x < w - 1 { seed(i + 1) }
      if i >= w { seed(i - w) }
      if i < count - w { seed(i + w) }
    }

    // Keyed ground: brightness as alpha (premultiplied, so colour stays as drawn over black).
    // A thin band just inside the fill's reach also keys by brightness, so the knock-out's edge
    // isn't a hard step: it's what `outside` would be without the thickening.
    for i in 0..<count where outside[i] || !ink[i] && nearOutside(i, outside, w: w, h: h) {
      let a = brightness[i]
      if a < 6 {
        px[i * 4] = 0
        px[i * 4 + 1] = 0
        px[i * 4 + 2] = 0
        px[i * 4 + 3] = 0
      } else {
        px[i * 4 + 3] = a
      }
    }
    return ctx.makeImage()
  }

  /// Whether a 4-neighbour of `i` is ground.
  private static func nearOutside(_ i: Int, _ outside: [Bool], w: Int, h: Int) -> Bool {
    let x = i % w
    return (x > 0 && outside[i - 1]) || (x < w - 1 && outside[i + 1])
      || (i >= w && outside[i - w]) || (i < w * h - w && outside[i + w])
  }

  /// `mask` with every true pixel spread `radius` pixels along one axis.
  private static func dilate(_ mask: [Bool], w: Int, h: Int, radius: Int, horizontal: Bool)
    -> [Bool]
  {
    var out = [Bool](repeating: false, count: mask.count)
    let lines = horizontal ? h : w, length = horizontal ? w : h
    for line in 0..<lines {
      func index(_ p: Int) -> Int { horizontal ? line * w + p : p * w + line }
      // Distance to the last ink pixel seen, forwards then backwards.
      var last = -radius - 1
      for p in 0..<length {
        if mask[index(p)] { last = p }
        if p - last <= radius { out[index(p)] = true }
      }
      last = length + radius
      for p in stride(from: length - 1, through: 0, by: -1) {
        if mask[index(p)] { last = p }
        if last - p <= radius { out[index(p)] = true }
      }
    }
    return out
  }
}
