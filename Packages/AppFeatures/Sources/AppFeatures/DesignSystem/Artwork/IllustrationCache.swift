import Dispatch
import RecipeKit
import Synchronization
import UIKit

/// Card-size copies of the bundled cocktail illustrations, decoded off the main thread.
///
/// The masters are 1024×1536 HEIC. Drawn as they are, each one is decoded on the main thread the
/// first time a card shows it (~10 ms on the simulator), which slowed the Library's first frame
/// and hitched fast scrolls. `prefetch` decodes the art that's about to show (the first screen at
/// launch, the next cards while scrolling) in the background at `pixelWidth`, and
/// `CocktailIllustration` draws that copy when it's big enough for the frame. Anything not ready
/// yet, or drawn larger (Recipe detail's header), uses the master as before.
enum IllustrationCache {
  /// Wide enough for a compact card on any iPhone (≤ 213 pt drawn at 3×).
  static let pixelWidth = 640

  /// How many upcoming cards' art to prefetch.
  static let lookahead = 12

  /// A prepared copy of `name`'s art, if one is ready and `minPixelWidth` fits in it.
  static func image(named name: String, minPixelWidth: CGFloat) -> UIImage? {
    guard minPixelWidth <= CGFloat(pixelWidth) else { return nil }
    return cache.object(forKey: name as NSString)
  }

  /// Starts decoding card-size copies of these recipes' illustrations in the background.
  static func prefetch(_ recipes: some Sequence<Recipe>) {
    for recipe in recipes {
      let name = Artwork.illustrationName(for: recipe)
      guard cache.object(forKey: name as NSString) == nil,
        state.withLock({ !$0.missing.contains(name) && $0.pending.insert(name).inserted })
      else { continue }
      queue.async {
        let image = decode(name)
        if let image { cache.setObject(image, forKey: name as NSString) }
        state.withLock {
          $0.pending.remove(name)
          if image == nil { $0.missing.insert(name) }
        }
      }
    }
  }

  private static func decode(_ name: String) -> UIImage? {
    guard let master = CocktailIllustration.image(named: name), master.size.width > 0 else {
      return nil
    }
    let width = CGFloat(pixelWidth)
    return master.preparingThumbnail(
      of: CGSize(width: width, height: width * master.size.height / master.size.width))
  }

  private struct State {
    /// Being decoded.
    var pending: Set<String> = []
    /// No bundled art (drawn procedurally instead).
    var missing: Set<String> = []
  }

  /// ~2.4 MB each at 640×960: about two screens of cards. NSCache is thread-safe.
  nonisolated(unsafe) private static let cache: NSCache<NSString, UIImage> = {
    let cache = NSCache<NSString, UIImage>()
    cache.countLimit = 2 * lookahead + 8
    return cache
  }()
  private static let state = Mutex(State())
  private static let queue = DispatchQueue(
    label: "IllustrationCache", qos: .userInitiated, attributes: .concurrent)
}
