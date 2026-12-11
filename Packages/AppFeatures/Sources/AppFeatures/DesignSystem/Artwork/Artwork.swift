import CocktailPlates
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
  case illustration(String, fallback: PlaceholderArt)
  /// A recipe's art in the app's `ArtStyle`: its painting, or its plate. Build it with
  /// `Artwork.recipe(_:)` / `.recipeCard(_:)`.
  case recipe(RecipeArt)

  /// Whether this draws as a whole plate card (title and all) in the current style: shown
  /// fitted, as a print, not as full-bleed art. Reads the style, so call it from a view body.
  var showsPlateCard: Bool {
    guard case .recipe(let art) = self, art.slot == .card else { return false }
    return Appearance.shared.current.plateStyle != nil
  }
}

/// A recipe's art, in whichever style the app is in when it draws. Holds the recipe, and builds
/// only what that style needs (the plate spec is cached; the painted fallback is built only
/// when there's no painting), so making one in a view body is cheap.
public struct RecipeArt: Hashable, Sendable {
  public var recipe: Recipe
  /// The part of the plate to show. Paintings ignore it: they frame themselves to the slot.
  public var slot: PlateSlot

  var plate: PlateSpec { RecipePlates.spec(recipe) }
  var illustration: String { Artwork.illustrationName(for: recipe) }
  var fallback: PlaceholderArt { PlaceholderArt(recipe: recipe) }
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
    case .recipe(let art):
      if let style = Appearance.shared.current.plateStyle {
        PlateArtView(spec: art.plate, slot: art.slot, style: style)
      } else if let image = CocktailIllustration.image(named: art.illustration) {
        CocktailIllustration(name: art.illustration, image: image)
      } else {
        PlaceholderArtView(art: art.fallback)
      }
    case .illustration(let name, let fallback):
      if let image = CocktailIllustration.image(named: name) {
        CocktailIllustration(name: name, image: image)
      } else {
        PlaceholderArtView(art: fallback)
      }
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
    // Clipping hides an overflowing (`.fill`) image but doesn't stop it catching taps meant
    // for the rows above and below.
    .contentShape(.rect)
    .accessibilityHidden(true)
  }
}
