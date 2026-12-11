import CoreGraphics
import Foundation

/// Plates, drawn at most once each: a memory cache of decoded images over a disk cache of
/// encoded ones, with background rendering for anything in neither (`RenderCache`).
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

  private let store: RenderCache<PlateRequest>

  /// - Parameters:
  ///   - directory: where encoded plates go; nil keeps them in memory only.
  ///   - memoryLimit: decoded bytes to keep (an image costs width × height × 4).
  ///   - diskLimit: encoded bytes to keep on disk.
  public init(directory: URL?, memoryLimit: Int = 96 << 20, diskLimit: Int = 200 << 20) {
    store = RenderCache(
      directory: directory, version: PlateRenderer.version, memoryLimit: memoryLimit,
      diskLimit: diskLimit, diskKey: RenderCache.jsonKey, render: PlateRenderer.image,
      finish: { request, image in
        request.ground.isClear ? CatalogArtRenderer.transparent(image) : image
      })
  }

  /// The plate if it's decoded in memory.
  public func cachedImage(_ request: PlateRequest) -> CGImage? { store.cachedImage(request) }

  /// The plate from memory or disk, or drawn in the background (and stored in both).
  public func image(_ request: PlateRequest) async -> CGImage? { await store.image(request) }

  /// Starts loading plates in the background.
  public func prefetch(_ requests: some Sequence<PlateRequest>) { store.prefetch(requests) }

  /// The plate from memory or disk, or drawn on the calling thread.
  public func imageNow(_ request: PlateRequest) -> CGImage? { store.imageNow(request) }

  /// Removes every cached plate, in memory and on disk.
  public func removeAll() { store.removeAll() }
}
