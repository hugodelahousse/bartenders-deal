import CatalogKit
import CoreGraphics
import Foundation

/// One catalog item's art at one size.
public struct CatalogArtRequest: Hashable, Codable, Sendable {
  public var spec: CatalogArtSpec
  public var style: PlateArtStyle
  /// The image's height; the width follows the art's 2:3 aspect.
  public var pixelHeight: Int

  public init(_ spec: CatalogArtSpec, style: PlateArtStyle = .riso, pixelHeight: Int) {
    self.spec = spec
    self.style = style
    self.pixelHeight = pixelHeight
  }

  public init(item: CatalogItem, style: PlateArtStyle = .riso, pixelHeight: Int) {
    self.init(CatalogArtSpec(item: item), style: style, pixelHeight: pixelHeight)
  }

  public var pixelWidth: Int {
    max(1, Int((Double(pixelHeight) * CatalogArtRenderer.aspect).rounded()))
  }

  // Dense dry ingredients need their actual coverage. Inferring alpha from the
  // brightest ink channel would let the row show through their darker grains.
  fileprivate var preservesCoverage: Bool {
    style == .riso && (spec.contents == .spices || spec.contents == .cubes)
  }

  /// Heights in steps, so nearby sizes share a cached image.
  public static func bucketedHeight(_ pixels: Double) -> Int {
    let step = 48.0
    return Int((max(pixels, 1) / step).rounded(.up) * step)
  }
}

/// Draws catalog items as generic, unbranded bottles and produce in the plates' riso or engraved
/// style. Pure and thread-safe. The result is opaque, ink on black; `transparent` turns it
/// into ink over a clear ground for any dark surface.
public enum CatalogArtRenderer {
  /// Bump when the drawing changes, so cached images are redrawn.
  public static let version = 4
  /// Width over height.
  public static let aspect = CatalogArtBuilder.width / CatalogArtBuilder.height

  public static func image(_ request: CatalogArtRequest) -> CGImage? {
    render(request, clearGround: false)
  }

  fileprivate static func render(_ request: CatalogArtRequest, clearGround: Bool) -> CGImage? {
    let scene = CatalogArtBuilder(
      request.spec, style: request.style.kind, pixelHeight: request.pixelHeight
    ).scene(clearGround: clearGround)
    return SceneRenderer(scene, width: request.pixelWidth, height: request.pixelHeight).render()
  }

  public static func svg(_ spec: CatalogArtSpec, style: PlateArtStyle = .riso) -> String {
    SVGWriter.svg(CatalogArtBuilder(spec, style: style.kind).scene())
  }

  /// `image` (ink screened onto black) as ink over a clear ground: alpha is the brightest
  /// channel, so it composites over black exactly as drawn, and over a dark surface nearly as
  /// screening would. Near-black turns fully clear.
  public static func transparent(_ image: CGImage) -> CGImage? {
    let w = image.width, h = image.height
    guard
      let ctx = CGContext.bitmap(
        width: w, height: h, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
          | CGBitmapInfo.byteOrder32Little.rawValue, bytesPerRow: w * 4),
      let data = ctx.data
    else { return nil }
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    let px = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
    for i in stride(from: 0, to: w * h * 4, by: 4) {
      // BGRA in memory.
      let a = max(px[i], px[i + 1], px[i + 2])
      if a < 6 {
        px[i] = 0
        px[i + 1] = 0
        px[i + 2] = 0
        px[i + 3] = 0
      } else {
        px[i + 3] = a
      }
    }
    return ctx.makeImage()
  }
}

/// Catalog art, drawn at most once per size: memory over disk over render, like `PlateCache`.
/// Images come back on a clear ground. The disk cache retains alpha for solid fills.
public final class CatalogArtCache: Sendable {
  /// Caches in the app's Caches folder.
  public static let shared = CatalogArtCache(
    directory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
      .appendingPathComponent("CatalogArt", isDirectory: true))

  private let store: RenderCache<CatalogArtRequest>

  public init(
    directory: URL?, memoryLimit: Int = 48 << 20, diskLimit: Int = 60 << 20,
    render: (@Sendable (CatalogArtRequest) -> CGImage?)? = nil
  ) {
    store = RenderCache(
      directory: directory, version: CatalogArtRenderer.version, memoryLimit: memoryLimit,
      diskLimit: diskLimit, diskKey: RenderCache.jsonKey,
      render: render ?? { CatalogArtRenderer.render($0, clearGround: $0.preservesCoverage) },
      finish: { $0.preservesCoverage ? $1 : CatalogArtRenderer.transparent($1) },
      keepsAlpha: { $0.preservesCoverage })
  }

  public func cachedImage(_ request: CatalogArtRequest) -> CGImage? { store.cachedImage(request) }
  public func image(_ request: CatalogArtRequest) async -> CGImage? { await store.image(request) }
  public func prefetch(_ requests: some Sequence<CatalogArtRequest>) { store.prefetch(requests) }
  public func imageNow(_ request: CatalogArtRequest) -> CGImage? { store.imageNow(request) }
  public func removeAll() { store.removeAll() }
}

extension PlateArtStyle {
  var kind: PlateStyleKind {
    switch self {
    case .engraved: .engraved
    case .riso: .riso
    }
  }
}
