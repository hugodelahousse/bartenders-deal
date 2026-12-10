import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import Synchronization
import UniformTypeIdentifiers

/// Plates, drawn at most once each: a memory cache of decoded images over a disk cache of
/// encoded ones, with background rendering for anything in neither.
///
/// - `cachedImage(_:)`: memory only, synchronous; safe to call from a view's body.
/// - `image(_:)`: memory, then disk, then render, off the calling thread. Concurrent requests for
///   the same plate share one render.
/// - `prefetch(_:)`: `image(_:)` for plates about to show, results dropped.
/// - `imageNow(_:)`: the same lookups on the calling thread, for snapshots and image exports
///   that can't wait.
///
/// Disk entries are keyed by the request and `PlateRenderer.version`, so a drawing change
/// invalidates them; other versions' folders are deleted on first use, and the folder is trimmed
/// to `diskLimit` bytes, least recently used first.
public final class PlateCache: Sendable {
  /// Caches in the app's Caches folder.
  public static let shared = PlateCache(
    directory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
      .appendingPathComponent("Plates", isDirectory: true))

  private let memory = MemoryCache()
  private let directory: URL?
  private let diskLimit: Int
  private let inFlight = Mutex<[PlateRequest: Task<CGImage?, Never>]>([:])
  private let prepared = Mutex(false)

  /// - Parameters:
  ///   - directory: where encoded plates go; nil keeps them in memory only.
  ///   - memoryLimit: decoded bytes to keep (an image costs width × height × 4).
  ///   - diskLimit: encoded bytes to keep on disk.
  public init(directory: URL?, memoryLimit: Int = 96 << 20, diskLimit: Int = 200 << 20) {
    self.directory = directory?.appendingPathComponent(
      "v\(PlateRenderer.version)", isDirectory: true)
    self.diskLimit = diskLimit
    memory.cache.totalCostLimit = memoryLimit
  }

  /// The plate if it's decoded in memory.
  public func cachedImage(_ request: PlateRequest) -> CGImage? {
    memory.cache.object(forKey: Key(request))?.image
  }

  /// The plate from memory or disk, or drawn in the background (and stored in both).
  public func image(_ request: PlateRequest) async -> CGImage? {
    if let hit = cachedImage(request) { return hit }
    let task = inFlight.withLock { tasks in
      if let task = tasks[request] { return task }
      let task = Task.detached(priority: .userInitiated) { [self] in
        let image = load(request)
        _ = inFlight.withLock { $0.removeValue(forKey: request) }
        return image
      }
      tasks[request] = task
      return task
    }
    return await task.value
  }

  /// Starts loading plates in the background.
  public func prefetch(_ requests: some Sequence<PlateRequest>) {
    for request in requests where cachedImage(request) == nil {
      Task.detached(priority: .utility) { [self] in _ = await image(request) }
    }
  }

  /// The plate from memory or disk, or drawn on the calling thread.
  public func imageNow(_ request: PlateRequest) -> CGImage? {
    cachedImage(request) ?? load(request)
  }

  /// Removes every cached plate, in memory and on disk.
  public func removeAll() {
    memory.cache.removeAllObjects()
    if let directory { try? FileManager.default.removeItem(at: directory) }
    prepared.withLock { $0 = false }
  }

  // MARK: Loading

  private func load(_ request: PlateRequest) -> CGImage? {
    if let hit = cachedImage(request) { return hit }
    let file = fileURL(request)
    if let file, let image = Self.decode(file) {
      remember(image, request)
      try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: file.path)
      return image
    }
    guard let image = PlateRenderer.image(request) else { return nil }
    remember(image, request)
    if let file { store(image, at: file) }
    return image
  }

  private func remember(_ image: CGImage, _ request: PlateRequest) {
    memory.cache.setObject(
      ImageBox(image), forKey: Key(request), cost: image.bytesPerRow * image.height)
  }

  private func fileURL(_ request: PlateRequest) -> URL? {
    guard let directory else { return nil }
    prepareDirectory()
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    guard let data = try? encoder.encode(request) else { return nil }
    let name = SHA256.hash(data: data).prefix(16).map { String(format: "%02x", $0) }.joined()
    return directory.appendingPathComponent(name + ".jpg")
  }

  /// JPEG at high quality: ~10× smaller than PNG for paper grain, and quick to decode.
  private func store(_ image: CGImage, at url: URL) {
    let tmp = url.appendingPathExtension("tmp")
    guard
      let dest = CGImageDestinationCreateWithURL(
        tmp as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
    else { return }
    CGImageDestinationAddImage(
      dest, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
    guard CGImageDestinationFinalize(dest) else { return }
    _ = try? FileManager.default.replaceItemAt(url, withItemAt: tmp)
  }

  /// Decoded now, not lazily on first draw (which would be on the main thread).
  private static func decode(_ url: URL) -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(
      source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
  }

  /// Once per cache: creates the folder, deletes other versions' folders, trims to the limit.
  private func prepareDirectory() {
    guard let directory else { return }
    let first = prepared.withLock { done in
      defer { done = true }
      return !done
    }
    guard first else { return }
    let fm = FileManager.default
    try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
    let parent = directory.deletingLastPathComponent()
    for other in (try? fm.contentsOfDirectory(at: parent, includingPropertiesForKeys: nil)) ?? []
    where other.lastPathComponent != directory.lastPathComponent {
      try? fm.removeItem(at: other)
    }
    let diskLimit = diskLimit
    Task.detached(priority: .background) { Self.trim(directory, to: diskLimit) }
  }

  private static func trim(_ directory: URL, to limit: Int) {
    let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey]
    let files =
      (try? FileManager.default.contentsOfDirectory(
        at: directory, includingPropertiesForKeys: Array(keys))) ?? []
    var entries = files.compactMap { url -> (url: URL, size: Int, date: Date)? in
      guard let v = try? url.resourceValues(forKeys: keys) else { return nil }
      return (url, v.fileSize ?? 0, v.contentModificationDate ?? .distantPast)
    }
    var total = entries.reduce(0) { $0 + $1.size }
    guard total > limit else { return }
    entries.sort { $0.date < $1.date }
    for entry in entries where total > limit {
      try? FileManager.default.removeItem(at: entry.url)
      total -= entry.size
    }
  }
}

/// NSCache is thread-safe; it isn't marked Sendable.
private final class MemoryCache: @unchecked Sendable {
  let cache = NSCache<Key, ImageBox>()
}

private final class Key: NSObject {
  let request: PlateRequest
  init(_ request: PlateRequest) { self.request = request }
  override var hash: Int { request.hashValue }
  override func isEqual(_ object: Any?) -> Bool { (object as? Key)?.request == request }
}

private final class ImageBox {
  let image: CGImage
  init(_ image: CGImage) { self.image = image }
}
