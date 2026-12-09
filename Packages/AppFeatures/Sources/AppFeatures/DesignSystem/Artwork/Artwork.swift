import SwiftUI
import UIKit

/// The image slot of a card or hero. The illustration style is not decided yet (#13), so nothing
/// in the design system may assume what the art looks like: dark photo, mid-tone painting or a
/// light, paper-white illustration must all work. Legibility comes from `LegibilityScrim`, never
/// from the art being dark.
public enum Artwork: Hashable, Sendable {
  /// An image from an asset catalog. `focus` is the point of the image kept in view when it's
  /// cropped to fill (0…1, like CSS `object-position`); drinks sit low in the frame.
  case asset(String, focus: UnitPoint = .init(x: 0.5, y: 0.7))
  /// Drawn placeholder. Used until real art lands, and as the fallback for a missing asset.
  case placeholder(PlaceholderArt)
}

/// Draws an `Artwork` filling its frame, cropped around its focus point.
public struct ArtworkView: View {
  let artwork: Artwork

  public init(_ artwork: Artwork) {
    self.artwork = artwork
  }

  public var body: some View {
    switch artwork {
    case .asset(let name, let focus):
      if let image = UIImage(named: name) {
        FocusedImage(image: image, focus: focus)
      } else {
        PlaceholderArtView(art: .init(seed: name))
      }
    case .placeholder(let art):
      PlaceholderArtView(art: art)
    }
  }
}

/// `scaledToFill`, but the crop keeps `focus` in view instead of always centering.
private struct FocusedImage: View {
  let image: UIImage
  let focus: UnitPoint

  var body: some View {
    GeometryReader { proxy in
      let frame = proxy.size
      let scale = max(frame.width / image.size.width, frame.height / image.size.height)
      let drawn = CGSize(width: image.size.width * scale, height: image.size.height * scale)
      Image(uiImage: image)
        .resizable()
        .frame(width: drawn.width, height: drawn.height)
        .offset(
          x: (frame.width - drawn.width) * focus.x,
          y: (frame.height - drawn.height) * focus.y)
    }
    .clipped()
    .accessibilityHidden(true)
  }
}
