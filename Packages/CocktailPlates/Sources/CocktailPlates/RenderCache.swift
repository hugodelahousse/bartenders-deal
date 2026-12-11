import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import Synchronization
import UniformTypeIdentifiers

/// Images drawn at most once each: a memory cache of decoded images over a disk cache of encoded
/// ones, with background rendering for anything in neither. `PlateCache` and `ArtPrintCache` are
/// this with their own renderer, folder and version.
///
/// - `cachedImage(_:)`: memory only, synchronous; safe to call from a view's body.
/// - `image(_:)`: memory, then disk, then render, off the calling thread. Concurrent requests for
///   the same image share one render.
/// - `prefetch(_:)`: `image(_:)` for images about to show, results dropped.
/// - `imageNow(_:)`: the same lookups on the calling thread, for snapshots and image exports
///   that can't wait.
///
/// Disk entries live in `directory/v<version>`, named by a hash of the request's `diskKey`, so a
/// drawing change (a new version) invalidates them; other versions' folders are deleted on first
/// use, and the folder is trimmed to `diskLimit` bytes, least recently used first. Entries are
/// JPEG (opaque) unless `keepsAlpha` says the request's image is transparent, then PNG; `finish`
/// turns what's stored into what callers get (after a render and after a disk read alike).
final class RenderCache<Request: Hashable & Sendable>: Sendable {
  private let memory = MemoryCache<Request>()
  private let directory: URL?
  private let diskLimit: Int
  private let diskKey: @Sendable (Request) -> Data?
  private let render: @Sendable (Request) -> CGImage?
  private let finish: @Sendable (Request, CGImage) -> CGImage?
  private let keepsAlpha: @Sendable (Request) -> Bool
  private let inFlight = Mutex<[Request: Task<CGImage?, Never>]>([:])
  private let prepared = Mutex(false)

  /// - Parameters:
  ///   - directory: where encoded images go; nil keeps them in memory only.
  ///   - version: bumped when the drawing changes.
  ///   - memoryLimit: decoded bytes to keep (an image costs width × height × 4).
  ///   - diskLimit: encoded bytes to keep on disk.
  ///   - diskKey: the request's stable identity on disk; nil skips the disk for it.
  ///   - keepsAlpha: whether the request's image has transparency to keep on disk (PNG).
  init(
    directory: URL?, version: Int, memoryLimit: Int, diskLimit: Int,
    diskKey: @escaping @Sendable (Request) -> Data?,
    render: @escaping @Sendable (Request) -> CGImage?,
    finish: @escaping @Sendable (Request, CGImage) -> CGImage? = { $1 },
    keepsAlpha: @escaping @Sendable (Request) -> Bool = { _ in false }
  ) {
    self.directory = directory?.appendingPathComponent("v\(version)", isDirectory: true)
    self.diskLimit = diskLimit
    self.diskKey = diskKey
    self.render = render
    self.finish = finish
    self.keepsAlpha = keepsAlpha
    memory.cache.totalCostLimit = memoryLimit
  }

  func cachedImage(_ request: Request) -> CGImage? {
    memory.cache.object(forKey: Key(request))?.image
  }

  func image(_ request: Request) async -> CGImage? {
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

  func prefetch(_ requests: some Sequence<Request>) {
    for request in requests where cachedImage(request) == nil {
      Task.detached(priority: .utility) { [self] in _ = await image(request) }
    }
  }

  func imageNow(_ request: Request) -> CGImage? {
    cachedImage(request) ?? load(request)
  }

  func removeAll() {
    memory.cache.removeAllObjects()
    if let directory { try? FileManager.default.removeItem(at: directory) }
    prepared.withLock { $0 = false }
  }

  // MARK: Loading

  private func load(_ request: Request) -> CGImage? {
    if let hit = cachedImage(request) { return hit }
    let file = fileURL(request)
    if let file, let stored = Self.decode(file), let image = finish(request, stored) {
      remember(image, request)
      try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: file.path)
      return image
    }
    guard let drawn = render(request), let image = finish(request, drawn) else { return nil }
    remember(image, request)
    if let file { store(drawn, at: file, alpha: keepsAlpha(request)) }
    return image
  }

  private func remember(_ image: CGImage, _ request: Request) {
    memory.cache.setObject(
      ImageBox(image), forKey: Key(request), cost: image.bytesPerRow * image.height)
  }

  private func fileURL(_ request: Request) -> URL? {
    guard let directory, let data = diskKey(request) else { return nil }
    prepareDirectory()
    let name = SHA256.hash(data: data).prefix(16).map { String(format: "%02x", $0) }.joined()
    return directory.appendingPathComponent(name + (keepsAlpha(request) ? ".png" : ".jpg"))
  }

  /// JPEG at high quality: ~10× smaller than PNG for paper grain, and quick to decode. PNG when
  /// the image's transparency has to survive.
  private func store(_ image: CGImage, at url: URL, alpha: Bool) {
    let tmp = url.appendingPathExtension("tmp")
    let type = alpha ? UTType.png : .jpeg
    guard
      let dest = CGImageDestinationCreateWithURL(tmp as CFURL, type.identifier as CFString, 1, nil)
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

extension RenderCache where Request: Encodable {
  /// The request's JSON with sorted keys: stable across launches.
  static func jsonKey(_ request: Request) -> Data? {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    return try? encoder.encode(request)
  }
}

/// NSCache is thread-safe; it isn't marked Sendable.
private final class MemoryCache<Request: Hashable>: @unchecked Sendable {
  let cache = NSCache<Key<Request>, ImageBox>()
}

private final class Key<Request: Hashable>: NSObject {
  let request: Request
  init(_ request: Request) { self.request = request }
  override var hash: Int { request.hashValue }
  override func isEqual(_ object: Any?) -> Bool { (object as? Key)?.request == request }
}

private final class ImageBox {
  let image: CGImage
  init(_ image: CGImage) { self.image = image }
}
