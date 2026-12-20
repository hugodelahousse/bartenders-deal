import CatalogKit
import CocktailPlates
import SwiftUI
import UIKit

/// A catalog item's art at one slot height, in one art style: the item drawn by
/// `CatalogArtRenderer` (a generic, unbranded bottle or piece of produce in the style of the
/// plates), in the background, cached in memory and on disk like the plates. Painted has no
/// catalog paintings (they showed real labels, #182), so it draws engraved, which shares its
/// low-light interface.
struct CatalogArt: Hashable, Sendable {
  let height: CGFloat
  let drawing: CatalogArtRequest

  init(_ item: CatalogItem, height: CGFloat, style: ArtStyle) {
    self.height = height
    drawing = CatalogArtRequest(
      item: item, style: style.plateStyle ?? .engraved,
      pixelHeight: Int((height * Self.scale).rounded()))
  }

  /// Pixels per point the art is drawn at, whatever the screen: one cached image per slot.
  static let scale: CGFloat = 3

  /// The art's slot height in the larger places (item detail, onboarding).
  static let height: CGFloat = 210

  /// In memory already: safe to call from a view's body.
  @MainActor func cached() -> UIImage? {
    CatalogArtCache.shared.cachedImage(drawing).map(Self.image)
  }

  /// From memory, disk or drawn, in the background.
  @MainActor func load() async -> UIImage? {
    await CatalogArtCache.shared.image(drawing).map(Self.image)
  }

  /// From memory, disk or drawn, on the calling thread: for snapshots.
  @MainActor func loadNow() -> UIImage? {
    CatalogArtCache.shared.imageNow(drawing).map(Self.image)
  }

  /// Starts drawing these items' art in the background, so a list scrolls in already drawn.
  static func prefetch(_ items: some Sequence<CatalogItem>, height: CGFloat, style: ArtStyle) {
    CatalogArtCache.shared.prefetch(
      items.map { CatalogArt($0, height: height, style: style).drawing })
  }

  private static func image(_ cgImage: CGImage) -> UIImage {
    UIImage(cgImage: cgImage, scale: scale, orientation: .up)
  }
}

/// A catalog item's art in the app's art style, fitted in a slot `height` tall. Shows the
/// item's category symbol until the art is ready; `scripts/shot` waits for it.
struct CatalogThumbnailView: View {
  let item: CatalogItem
  var height = CatalogArt.height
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
          .font(height < CatalogArt.height ? .title2 : .largeTitle)
          .foregroundStyle(Color.textSecondary)
      }
    }
    .frame(maxWidth: .infinity)
    .frame(height: height)
    .accessibilityHidden(true)
    .task(id: art) {
      guard thumbnail == nil else { return }
      let image = await art.load()
      guard !Task.isCancelled else { return }
      loaded = (art, image)
    }
    .screenshotPending(thumbnail == nil && !finished)
  }
}
