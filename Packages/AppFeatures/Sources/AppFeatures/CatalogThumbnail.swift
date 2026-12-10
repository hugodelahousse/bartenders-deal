import CatalogKit
import CocktailPlates
import ImageIO
import SwiftUI
import UIKit

/// A catalog item's art at one slot height, in one art style. Painted and engraved show the
/// bundled painting. Riso draws the item instead (`CatalogArtRenderer`: a generic, unbranded
/// bottle or piece of produce in the plates' inks, grain and misregistration), in the background,
/// cached in memory and on disk like the plates; every item has one, painting or not.
struct CatalogArt: Hashable, Sendable {
  let imageName: String
  let height: CGFloat
  /// The drawing to show instead of the painting.
  let drawing: CatalogArtRequest?

  init(_ item: CatalogItem, height: CGFloat, style: ArtStyle) {
    imageName = item.imageName
    self.height = height
    drawing =
      style == .riso
      ? CatalogArtRequest(item: item, pixelHeight: Int((height * Self.scale).rounded())) : nil
  }

  /// Pixels per point the art is drawn at, whatever the screen: one cached image per slot.
  static let scale: CGFloat = 3

  /// The painting in the bundle, if the item has one.
  var url: URL? { CatalogThumbnails.url(named: imageName) }

  /// Whether there's anything to show: a drawing, or a painting.
  var exists: Bool { drawing != nil || url != nil }

  /// In memory already: safe to call from a view's body.
  @MainActor func cached() -> UIImage? {
    if let drawing { return CatalogArtCache.shared.cachedImage(drawing).map(Self.image) }
    return url.flatMap { CatalogThumbnails.cached($0, height: height) }
  }

  /// From memory, disk or drawn, in the background.
  @MainActor func load() async -> UIImage? {
    if let drawing { return await CatalogArtCache.shared.image(drawing).map(Self.image) }
    guard let url else { return nil }
    return await CatalogThumbnails.load(url, height: height)
  }

  /// From memory, disk or drawn, on the calling thread: for snapshots.
  @MainActor func loadNow() -> UIImage? {
    if let drawing { return CatalogArtCache.shared.imageNow(drawing).map(Self.image) }
    guard let url else { return nil }
    return CatalogThumbnails.loadNow(url, height: height)
  }

  /// Starts drawing these items' art in the background, so a list scrolls in already drawn.
  /// Nothing for the paintings, which decode fast enough on demand.
  static func prefetch(_ items: some Sequence<CatalogItem>, height: CGFloat, style: ArtStyle) {
    CatalogArtCache.shared.prefetch(
      items.compactMap { CatalogArt($0, height: height, style: style).drawing })
  }

  private static func image(_ cgImage: CGImage) -> UIImage {
    UIImage(cgImage: cgImage, scale: scale, orientation: .up)
  }
}

@MainActor
enum CatalogThumbnails {
  static let height: CGFloat = 210
  private static let cache: NSCache<NSString, UIImage> = {
    let cache = NSCache<NSString, UIImage>()
    cache.totalCostLimit = 12 * 1024 * 1024
    return cache
  }()

  static func url(for item: CatalogItem) -> URL? { url(named: item.imageName) }

  nonisolated static func url(named name: String) -> URL? {
    Bundle.module.url(forResource: name, withExtension: "jpg", subdirectory: "Catalog")
  }

  static func cached(_ url: URL, height: CGFloat = height) -> UIImage? {
    cache.object(forKey: cacheKey(url, pixelLimit: Int(height * 3)))
  }

  static func load(_ url: URL, height: CGFloat = height) async -> UIImage? {
    let pixelLimit = Int(height * 3)
    let key = cacheKey(url, pixelLimit: pixelLimit)
    if let image = cache.object(forKey: key) { return image }
    guard let cgImage = await decode(url, maxPixelSize: pixelLimit), !Task.isCancelled else {
      return nil
    }
    return remember(cgImage, key)
  }

  static func loadNow(_ url: URL, height: CGFloat = height) -> UIImage? {
    let pixelLimit = Int(height * 3)
    let key = cacheKey(url, pixelLimit: pixelLimit)
    if let image = cache.object(forKey: key) { return image }
    return decodeSync(url, maxPixelSize: pixelLimit).map { remember($0, key) }
  }

  private static func remember(_ cgImage: CGImage, _ key: NSString) -> UIImage {
    let image = UIImage(cgImage: cgImage)
    cache.setObject(image, forKey: key, cost: cgImage.bytesPerRow * cgImage.height)
    return image
  }

  private static func cacheKey(_ url: URL, pixelLimit: Int) -> NSString {
    "\(url.absoluteString)#\(pixelLimit)" as NSString
  }

  @concurrent private static func decode(_ url: URL, maxPixelSize: Int) async -> CGImage? {
    guard !Task.isCancelled else { return nil }
    return decodeSync(url, maxPixelSize: maxPixelSize)
  }

  /// The painting scaled to fit `maxPixelSize` on its long side, decoded now.
  private nonisolated static func decodeSync(_ url: URL, maxPixelSize: Int) -> CGImage? {
    guard
      let source = CGImageSourceCreateWithURL(
        url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary)
    else { return nil }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
    ]
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
  }

}

/// A catalog item's art in the app's art style, fitted in a slot `height` tall. Shows the
/// item's category symbol until the art is ready; `scripts/shot` waits for it.
struct CatalogThumbnailView: View {
  let item: CatalogItem
  var height = CatalogThumbnails.height
  @Environment(\.plateRendersSynchronously) private var synchronous
  @State private var loaded: (art: CatalogArt, image: UIImage?)?

  var body: some View {
    let art = CatalogArt(item, height: height, style: Appearance.shared.current)
    let finished = loaded?.art == art
    let thumbnail = finished ? loaded?.image : (synchronous ? art.loadNow() : art.cached())
    Group {
      if let thumbnail {
        Image(uiImage: thumbnail)
          .resizable()
          .scaledToFit()
      } else {
        Image(systemName: item.category.isAlcoholic ? "wineglass" : "shippingbox")
          .font(height < CatalogThumbnails.height ? .title2 : .largeTitle)
          .foregroundStyle(Color.textSecondary)
      }
    }
    .frame(maxWidth: .infinity)
    .frame(height: height)
    // The paintings have a black ground; a drawing is ink over a clear one, so it sits on
    // whatever surface it's on (a card, a list row) instead of in a black box.
    .background(art.drawing != nil ? Color.clear : Color.dsBackground)
    .accessibilityHidden(true)
    .task(id: art) {
      guard art.exists, thumbnail == nil else { return }
      let image = await art.load()
      guard !Task.isCancelled else { return }
      loaded = (art, image)
    }
    .screenshotPending(art.exists && thumbnail == nil && !finished)
  }
}
