import RecipeKit
import SwiftUI
import UIKit

/// The image slot of a card or hero. Cocktail art is painterly and falls to black at every edge
/// (docs/illustration-style.md, #13), but components still must not rely on the art being dark:
/// legibility comes from `LegibilityScrim`.
public enum Artwork: Hashable, Sendable {
  /// An image from an asset catalog. `focus` is the point of the image kept in view when it's
  /// cropped to fill (0…1, like CSS `object-position`); drinks sit low in the frame.
  case asset(String, focus: UnitPoint = .init(x: 0.5, y: 0.7))
  /// Drawn placeholder. Used until real art lands, and as the fallback for a missing asset.
  case placeholder(PlaceholderArt)
  /// A 2:3 cocktail illustration from the bundled `Cocktails.xcassets`, named by recipe ID, framed
  /// per the style guide for whatever slot it fills (see `CocktailIllustration`). Draws `fallback`
  /// when the recipe has no art yet. Build it with `Artwork.cocktail(_:)`.
  case illustration(String, fallback: IllustrationFallback)

  public enum IllustrationFallback: Hashable, Sendable {
    case seed(String)
    case recipe(Recipe)

    var art: PlaceholderArt {
      switch self {
      case .seed(let seed): PlaceholderArt(seed: seed)
      case .recipe(let recipe): PlaceholderArt(recipe: recipe)
      }
    }
  }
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
    case .illustration(let name, let fallback):
      CocktailIllustration(name: name, fallback: fallback)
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
