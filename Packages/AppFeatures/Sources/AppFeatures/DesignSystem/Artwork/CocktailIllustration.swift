import RecipeKit
import SwiftUI
import UIKit

extension Artwork {
  /// The recipe's illustration: its own `image` asset if it names one, otherwise the bundled art
  /// keyed by recipe ID (`iba.negroni`). Falls back to the drink drawn
  /// procedurally from the recipe (`Procedural/`).
  public static func cocktail(_ recipe: Recipe) -> Artwork {
    .illustration(illustrationName(for: recipe), fallback: PlaceholderArt(recipe: recipe))
  }

  /// The asset name `cocktail(_:)` looks up for `recipe`.
  static func illustrationName(for recipe: Recipe) -> String {
    switch recipe.image {
    case .asset(let name): name
    case .file, nil: recipe.id
    }
  }

  /// Bundled art for a recipe ID, with a seeded placeholder when there is none.
  public static func cocktail(id: String) -> Artwork {
    .illustration(id, fallback: PlaceholderArt(seed: id))
  }
}

/// Draws a 2:3 cocktail master in any frame, following the framing rules in
/// docs/illustration-style.md:
/// - 2:3 or taller (recipe hero): the whole image, cropped at the sides if needed.
/// - Between 2:3 and 1:1: full width, and the window slides from the top of the image toward the
///   card crop as the frame gets squarer.
/// - 1:1 (browse card, thumbnail): full width, top edge at 22% of the image height.
/// - Wider than 1:1 (wide cards): the 1:1 crop at full height, centered on black. The art's edges
///   are black, so no seam shows. Never cropped tighter: tall garnishes would be cut.
///
/// Cards draw a card-size copy from `IllustrationCache` when one is ready, so they don't decode
/// the full master on the main thread.
struct CocktailIllustration: View {
  /// The asset name, for `IllustrationCache`.
  var name: String? = nil
  let image: UIImage
  @Environment(\.displayScale) private var displayScale

  /// Top of the 1:1 card crop, as a fraction of the image height.
  static let cardCropTop: CGFloat = 0.22

  /// Draw every recipe procedurally and ignore the bundled paintings (#113), for one consistent
  /// look while the paintings are under review. Launch with `-proceduralArt YES`, or set the
  /// `proceduralArt` user default on a simulator. Read once, at first use.
  nonisolated static let paintingsDisabled = UserDefaults.standard.bool(forKey: "proceduralArt")

  /// Spike for #113 direction A: draw procedural drinks as engravings. Launch with
  /// `-engravedArt YES`, or set the `engravedArt` user default on a simulator.
  nonisolated static let engraved = UserDefaults.standard.bool(forKey: "engravedArt")

  nonisolated static func image(named name: String) -> UIImage? {
    guard !paintingsDisabled else { return nil }
    return UIImage(named: name, in: .module, with: nil)
  }

  /// Whether bundled art exists for a recipe ID.
  static func hasArt(for id: String) -> Bool { image(named: id) != nil }

  /// Where to draw the image (size and origin, in the frame's coordinates) so it fills `frame`.
  static func layout(imageSize: CGSize, in frame: CGSize) -> CGRect {
    guard imageSize.width > 0, imageSize.height > 0, frame.width > 0, frame.height > 0 else {
      return .zero
    }
    let imageAspect = imageSize.width / imageSize.height  // 2:3 → 0.667
    let frameAspect = frame.width / frame.height
    if frameAspect <= imageAspect {
      // Taller than the art: fill the height, center horizontally.
      let scale = frame.height / imageSize.height
      let w = imageSize.width * scale
      return CGRect(x: (frame.width - w) / 2, y: 0, width: w, height: frame.height)
    }
    if frameAspect >= 1 {
      // Wider than square: the square card crop fits the height, centered.
      let scale = frame.height / imageSize.width  // the crop is imageSize.width tall
      let w = imageSize.width * scale
      let h = imageSize.height * scale
      return CGRect(
        x: (frame.width - w) / 2, y: -cardCropTop * h, width: w, height: h)
    }
    // Between 2:3 and 1:1: fill the width; visible fraction f of the height goes from 1 to 2/3.
    let scale = frame.width / imageSize.width
    let h = imageSize.height * scale
    let visible = frame.height / h
    let top = cardCropTop * (1 - visible) / (1 - imageAspect)
    return CGRect(x: 0, y: -top * h, width: frame.width, height: h)
  }

  var body: some View {
    GeometryReader { proxy in
      let rect = Self.layout(imageSize: image.size, in: proxy.size)
      let prepared = name.flatMap {
        IllustrationCache.image(named: $0, minPixelWidth: rect.width * displayScale)
      }
      Image(uiImage: prepared ?? image)
        .resizable()
        .frame(width: rect.width, height: rect.height)
        .offset(x: rect.minX, y: rect.minY)
    }
    .background(.black)
    .clipped()
    .accessibilityHidden(true)
  }
}
