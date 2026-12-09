import RecipeKit
import SwiftUI
import UIKit

extension Artwork {
  /// The recipe's illustration: its own `image` asset if it names one, otherwise the bundled art
  /// keyed by recipe ID (`iba.negroni`). Falls back to the drink drawn
  /// procedurally from the recipe (`Procedural/`).
  public static func cocktail(_ recipe: Recipe) -> Artwork {
    let name: String =
      switch recipe.image {
      case .asset(let name): name
      case .file, nil: recipe.id
      }
    return .illustration(name, fallback: .recipe(recipe))
  }

  /// Bundled art for a recipe ID, with a seeded placeholder when there is none.
  public static func cocktail(id: String) -> Artwork {
    .illustration(id, fallback: .seed(id))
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
struct CocktailIllustration: View {
  let name: String
  let fallback: Artwork.IllustrationFallback
  @Environment(\.displayScale) private var displayScale
  @State private var result: Result?

  private struct Result {
    let request: CocktailThumbnails.Request
    let image: UIImage?
  }

  nonisolated static let masterSize = CGSize(width: 1024, height: 1536)

  /// Top of the 1:1 card crop, as a fraction of the image height.
  static let cardCropTop: CGFloat = 0.22

  /// Whether bundled art exists for a recipe ID.
  static func hasArt(for id: String) -> Bool {
    UIImage(named: id, in: .module, compatibleWith: nil) != nil
  }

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
      let rect = Self.layout(imageSize: Self.masterSize, in: proxy.size)
      let request = CocktailThumbnails.Request(
        name: name, drawnSize: rect.size, scale: displayScale)
      let current = result.flatMap { $0.request == request ? $0 : nil }
      let image = current?.image ?? request.flatMap(CocktailThumbnails.cached)
      Color.black
        .overlay(alignment: .topLeading) {
          if let image {
            Image(uiImage: image)
              .resizable()
              .frame(width: rect.width, height: rect.height)
              .offset(x: rect.minX, y: rect.minY)
          } else if current != nil {
            PlaceholderArtView(art: fallback.art)
              .frame(width: proxy.size.width, height: proxy.size.height)
          } else if let request {
            Color.clear
              .task(id: request) {
                let image = await CocktailThumbnails.load(request)
                guard !Task.isCancelled else { return }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                  result = Result(request: request, image: image)
                }
              }
          }
        }
        .screenshotPending(request != nil && current == nil && image == nil)
    }
    .clipped()
    .accessibilityHidden(true)
  }
}
