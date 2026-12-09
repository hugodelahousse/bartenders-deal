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

  private final class Job {
    var waiters: [UUID: CheckedContinuation<UIImage?, Never>] = [:]
    var task: Task<Void, Never>?
  }

  private static var jobs: [Request: Job] = [:]
  private static var queued: [Request] = []
  private static var running = 0
  private static let decodeLimit = 2

  static func cached(_ request: Request) -> UIImage? {
    cache.object(forKey: request.key)
  }

  static func load(_ request: Request) async -> UIImage? {
    guard !Task.isCancelled else { return nil }
    if let image = cached(request) { return image }
    let waiter = UUID()
    return await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        guard !Task.isCancelled else {
          continuation.resume(returning: nil)
          return
        }
        if let image = cached(request) {
          continuation.resume(returning: image)
          return
        }
        let job = jobs[request] ?? Job()
        if jobs[request] == nil {
          jobs[request] = job
          queued.append(request)
        }
        job.waiters[waiter] = continuation
        startQueuedDecodes()
      }
    } onCancel: {
      Task { @MainActor in cancel(waiter, for: request) }
    }
  }

  private static func cancel(_ waiter: UUID, for request: Request) {
    guard let job = jobs[request], let continuation = job.waiters.removeValue(forKey: waiter)
    else { return }
    if job.waiters.isEmpty {
      jobs.removeValue(forKey: request)
      if let task = job.task {
        task.cancel()
      } else {
        queued.removeAll { $0 == request }
      }
    }
    continuation.resume(returning: nil)
  }

  private static func startQueuedDecodes() {
    while running < decodeLimit, !queued.isEmpty {
      let request = queued.removeFirst()
      guard let job = jobs[request] else { continue }
      running += 1
      job.task = Task {
        let thumbnail = await decode(request)
        finish(thumbnail, for: request, job: job)
      }
    }
  }

  private static func finish(_ thumbnail: CGImage?, for request: Request, job: Job) {
    running -= 1
    job.task = nil
    if jobs[request] === job {
      jobs.removeValue(forKey: request)
      let image = thumbnail.map { UIImage(cgImage: $0) }
      if let image, let thumbnail {
        cache.setObject(image, forKey: request.key, cost: thumbnail.bytesPerRow * thumbnail.height)
      }
      for waiter in job.waiters.values {
        waiter.resume(returning: image)
      }
      job.waiters.removeAll()
    }
    startQueuedDecodes()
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
