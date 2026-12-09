import CatalogKit
import ImageIO
import SwiftUI
import UIKit

@MainActor
enum CatalogThumbnails {
  static let height: CGFloat = 210
  private static let pixelLimit = Int(height * 3)
  private static let cache: NSCache<NSURL, UIImage> = {
    let cache = NSCache<NSURL, UIImage>()
    cache.totalCostLimit = 12 * 1024 * 1024
    return cache
  }()

  static func url(for item: CatalogItem) -> URL? {
    Bundle.module.url(forResource: item.imageName, withExtension: "jpg", subdirectory: "Catalog")
  }

  static func cached(_ url: URL) -> UIImage? {
    cache.object(forKey: url as NSURL)
  }

  static func load(_ url: URL) async -> UIImage? {
    if let image = cached(url) { return image }
    guard let cgImage = await decode(url, maxPixelSize: pixelLimit), !Task.isCancelled else {
      return nil
    }
    let image = UIImage(cgImage: cgImage)
    cache.setObject(image, forKey: url as NSURL, cost: cgImage.bytesPerRow * cgImage.height)
    return image
  }

  @concurrent private static func decode(_ url: URL, maxPixelSize: Int) async -> CGImage? {
    guard !Task.isCancelled,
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

struct CatalogThumbnailView: View {
  let item: CatalogItem
  @State private var image: UIImage?
  @State private var finished = false

  var body: some View {
    let url = CatalogThumbnails.url(for: item)
    let thumbnail = image ?? url.flatMap(CatalogThumbnails.cached)
    Group {
      if let thumbnail {
        Image(uiImage: thumbnail)
          .resizable()
          .scaledToFit()
      } else {
        Image(systemName: item.category.isAlcoholic ? "wineglass" : "shippingbox")
          .font(.largeTitle)
          .foregroundStyle(Color.textSecondary)
      }
    }
    .frame(maxWidth: .infinity)
    .frame(height: CatalogThumbnails.height)
    .background(Color.dsBackground)
    .accessibilityHidden(true)
    .task(id: url) {
      guard let url else { return }
      let loaded = await CatalogThumbnails.load(url)
      guard !Task.isCancelled else { return }
      image = loaded
      finished = true
    }
    .screenshotPending(url != nil && thumbnail == nil && !finished)
  }
}
