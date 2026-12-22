import CatalogKit
import CocktailPlates
import RecipeKit
import SwiftUI

/// Backdrop only. Leave a little space behind the glass, with the recipe's own
/// bottles and produce in the wings. It never owns a touch or tracks progress.
struct MakeItShelf: View {
  let recipe: Recipe
  var zoom: CGFloat = 1
  private var height: CGFloat { 126 * zoom }

  @MainActor
  static func items(for recipe: Recipe) -> [CatalogItem] {
    var seen = Set<CatalogItemID>()
    return Array(
      recipe.ingredients.compactMap { ingredient -> CatalogItem? in
        guard let item = IngredientArtworkIndex.shared.item(named: ingredient.name),
          seen.insert(item.id).inserted
        else { return nil }
        return item
      }.prefix(6))
  }

  var body: some View {
    let items = Self.items(for: recipe)
    if !items.isEmpty {
      HStack(alignment: .bottom, spacing: 0) {
        ForEach(items) { item in
          drawing(item)
        }
      }
      .padding(.horizontal, Theme.Space.l)
      .frame(maxWidth: .infinity)
      .background(alignment: .bottom) { ledge }
      .blur(radius: 0.8)
      .mask(
        LinearGradient(
          colors: [.white, .white.opacity(0.45), .white], startPoint: .leading, endPoint: .trailing)
      )
      .opacity(0.42)
      .accessibilityHidden(true)
      .allowsHitTesting(false)
    }
  }

  private func drawing(_ item: CatalogItem) -> some View {
    let subject = CatalogArtSpec(item: item).subject
    // The renderer centres each object on a 2:3 sheet. Allow for the margin below the
    // ink, and keep spirits taller than produce, jars and bitters.
    let (scale, foot): (CGFloat, CGFloat) =
      switch subject {
      case .produce(.mint), .produce(.basil), .produce(.celery): (0.62, 0.11)
      case .produce: (0.62, 0.18)
      case .vessel(.bowl): (0.65, 0.36)
      case .vessel(.jar), .vessel(.can): (0.65, 0.16)
      case .vessel(.cup): (0.65, 0.25)
      case .vessel(.bitters), .vessel(.vial), .vessel(.milk), .vessel(.soda): (0.74, 0.06)
      case .vessel(.shouldered), .vessel(.squat), .vessel(.round): (0.91, 0.06)
      default: (1, 0.06)
      }
    let drawingHeight = height * scale
    return CatalogThumbnailView(item: item, height: height)
      .frame(width: height * CatalogArtRenderer.aspect)
      .scaleEffect(drawingHeight / height, anchor: .bottom)
      .offset(y: drawingHeight * foot - 8 * zoom)
      .frame(minWidth: 0, maxWidth: 84 * zoom, maxHeight: height, alignment: .bottom)
  }

  private var ledge: some View {
    Canvas { context, size in
      let w = size.width
      let edge = Path { p in
        p.move(to: CGPoint(x: 12, y: 0))
        p.addLine(to: CGPoint(x: w - 12, y: 0))
        p.addLine(to: CGPoint(x: w, y: 9))
        p.addLine(to: CGPoint(x: 0, y: 9))
        p.closeSubpath()
      }
      context.fill(edge, with: .color(Color.textPrimary.opacity(0.16)))
      context.stroke(edge, with: .color(Color.textPrimary.opacity(0.55)), lineWidth: 0.75)
      context.fill(
        Path(CGRect(x: 0, y: 10, width: w, height: 3)),
        with: .color(Color.misregister.opacity(0.5)))
    }
    .frame(height: 13)
    .accessibilityHidden(true)
  }
}
