import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// Paints a drink into one bitmap and caches it, so a drink is painted once per size and then
/// only drawn. Bitmaps live in memory (bounded, purged under pressure) and on disk
/// (Caches/PaintedDrinks), keyed by the drink's params, size, framing and `kitVersion`.
@MainActor
enum PaintedDrinkRenderer {
  /// Bump when the painting changes, so disk caches from older builds are ignored.
  nonisolated static let kitVersion = 4
  nonisolated static let scale: CGFloat = 2

  nonisolated static func key(_ drink: PaintedDrink, size: CGSize, framing: DrinkStage.Framing)
    -> String
  {
    "v\(kitVersion)|\(drink.stableKey)|\(Int(size.width))x\(Int(size.height))@\(Int(scale))|\(framing)"
  }

  /// The bitmap if it's in memory or on disk, without painting.
  nonisolated static func cached(key: String) async -> CGImage? {
    if let image = await PaintedDrinkCache.shared.image(key) { return image }
    let disk = await Task.detached(priority: .userInitiated) { PaintedDrinkDisk.read(key) }.value
    guard let disk else { return nil }
    await PaintedDrinkCache.shared.store(disk, key)
    return disk
  }

  /// The bitmap from memory, or painted now (then cached in memory and on disk).
  static func image(_ drink: PaintedDrink, size: CGSize, framing: DrinkStage.Framing) -> CGImage? {
    guard size.width >= 1, size.height >= 1 else { return nil }
    let key = key(drink, size: size, framing: framing)
    if let image = PaintedDrinkCache.shared.image(key) { return image }
    if !DrinkKit.manifest.bases.isEmpty,
      let image = DrinkKit.render(drink, size: size, scale: scale, framing: framing)
    {
      PaintedDrinkCache.shared.store(image, key)
      Task.detached(priority: .utility) { PaintedDrinkDisk.write(image, key) }
      return image
    }
    let stage = DrinkStage(drink: drink, size: size, framing: framing)
    let view = Canvas(opaque: true) { context, _ in paint(stage, into: context) }
      .frame(width: size.width, height: size.height)
    let renderer = ImageRenderer(content: view)
    renderer.scale = scale
    renderer.isOpaque = true
    guard let image = renderer.cgImage else { return nil }
    PaintedDrinkCache.shared.store(image, key)
    Task.detached(priority: .utility) { PaintedDrinkDisk.write(image, key) }
    return image
  }

  /// The whole drink, back to front, in one pass. What's seen through the glass (its far wall,
  /// the liquid, the ice) is clipped to it; ice may heap above the rim.
  static func paint(_ s: DrinkStage, into context: GraphicsContext) {
    let p = Painter(context)
    var inGlass = context
    inGlass.clip(to: s.silhouette)
    var iceClip = context
    iceClip.clipToLayer { mask in
      mask.fill(s.silhouette, with: .color(.black))
      mask.fill(Path(CGRect(x: 0, y: 0, width: s.size.width, height: s.y(0))), with: .color(.black))
    }
    let glass = Painter(context: inGlass, stamps: p.stamps)
    var salt: UInt64 = 0
    func rng() -> PaintRNG {
      salt += 1
      return PaintRNG(seed: s.seed, salt: salt)
    }
    var r = rng()
    Setting.backdrop(p, s, &r)
    r = rng()
    Setting.floor(p, s, &r)
    r = rng()
    GlassPainting.back(glass, s, &r)
    r = rng()
    LiquidPainting.paint(glass, s, &r)
    r = rng()
    GarnishPainting.paint(p, s, inDrink: true, &r)
    r = rng()
    IcePainting.paint(Painter(context: iceClip, stamps: p.stamps), s, &r)
    r = rng()
    GlassPainting.front(p, s, &r)
    r = rng()
    GarnishPainting.paint(p, s, inDrink: false, &r)
    // Every edge falls to black.
    context.fill(
      Path(CGRect(origin: .zero, size: s.size)),
      with: .radialGradient(
        Gradient(stops: [
          .init(color: .clear, location: 0.55), .init(color: .black.opacity(0.8), location: 0.85),
          .init(color: .black, location: 1),
        ]), center: CGPoint(x: s.size.width * 0.48, y: s.size.height * 0.55), startRadius: 0,
        endRadius: max(s.size.width, s.size.height) * 0.6))
  }
}

/// In-memory bitmaps, bounded by bytes; NSCache also drops them under memory pressure.
@MainActor
final class PaintedDrinkCache {
  static let shared = PaintedDrinkCache()

  private final class Box {
    let image: CGImage
    init(_ image: CGImage) { self.image = image }
  }

  private let cache: NSCache<NSString, Box> = {
    let c = NSCache<NSString, Box>()
    c.totalCostLimit = 64 << 20
    return c
  }()

  func image(_ key: String) -> CGImage? { cache.object(forKey: key as NSString)?.image }

  func store(_ image: CGImage, _ key: String) {
    cache.setObject(Box(image), forKey: key as NSString, cost: image.bytesPerRow * image.height)
  }

  func removeAll() { cache.removeAllObjects() }
}

/// Painted drinks on disk, as PNGs named by a stable hash of their key.
enum PaintedDrinkDisk {
  static let directory: URL = {
    let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
    return base.appendingPathComponent("PaintedDrinks", isDirectory: true)
  }()

  static func url(_ key: String) -> URL {
    // FNV-1a: stable across launches, unlike `hashValue`.
    var hash: UInt64 = 0xcbf2_9ce4_8422_2325
    for byte in key.utf8 {
      hash ^= UInt64(byte)
      hash = hash &* 0x100_0000_01b3
    }
    return directory.appendingPathComponent(String(hash, radix: 16) + ".png")
  }

  static func read(_ key: String) -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(url(key) as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(
      source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
  }

  static func write(_ image: CGImage, _ key: String) {
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    guard
      let dest = CGImageDestinationCreateWithURL(
        url(key) as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { return }
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
  }
}
