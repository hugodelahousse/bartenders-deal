import ImageIO
import UIKit

@MainActor
enum CocktailThumbnails {
  struct Request: Hashable, Sendable {
    let name: String
    let maxPixelSize: Int

    init?(name: String, drawnSize: CGSize, scale: CGFloat) {
      let pixels = max(drawnSize.width, drawnSize.height) * scale
      guard pixels.isFinite, pixels > 0 else { return nil }
      self.name = name
      maxPixelSize = Int(
        min((pixels / 32).rounded(.up) * 32, CocktailIllustration.masterSize.height))
    }

    fileprivate var key: NSString { "\(maxPixelSize):\(name)" as NSString }
  }

  private static let cache: NSCache<NSString, UIImage> = {
    let cache = NSCache<NSString, UIImage>()
    cache.countLimit = 64
    cache.totalCostLimit = 24 * 1024 * 1024
    return cache
  }()

  static func cached(_ request: Request) -> UIImage? {
    cache.object(forKey: request.key)
  }

  static func load(_ request: Request) async -> UIImage? {
    guard !Task.isCancelled else { return nil }
    if let image = cached(request) { return image }
    guard let thumbnail = await decode(request), !Task.isCancelled else { return nil }
    if let image = cached(request) { return image }
    let image = UIImage(cgImage: thumbnail)
    cache.setObject(image, forKey: request.key, cost: thumbnail.bytesPerRow * thumbnail.height)
    return image
  }

  @concurrent private static func decode(_ request: Request) async -> CGImage? {
    guard !Task.isCancelled,
      let data = NSDataAsset(name: request.name, bundle: .module)?.data,
      let source = CGImageSourceCreateWithData(
        data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let width = properties[kCGImagePropertyPixelWidth] as? Int,
      let height = properties[kCGImagePropertyPixelHeight] as? Int,
      !Task.isCancelled
    else { return nil }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: min(request.maxPixelSize, max(width, height)),
    ]
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
  }
}
