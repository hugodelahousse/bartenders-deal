import CatalogKit
import SwiftUI

/// The catalog item whose art stands for an ingredient. Where several items match, painted
/// prefers one with a bundled painting (lime juice for limes: the fruit has none); engraved and
/// riso draw every item, so they prefer the produce itself.
@MainActor
struct IngredientArtworkIndex {
  static let height: CGFloat = 58
  static let bundled = Self(catalog: CatalogData.bundled)
  static let drawn = Self(catalog: CatalogData.bundled, drawn: true)

  static func forStyle(_ style: ArtStyle) -> Self { style.plateStyle == nil ? bundled : drawn }

  let items: [IngredientKey: CatalogItem]
  private let namedItems: [String: CatalogItem]
  private let ingredients: any IngredientCatalog

  init(
    catalog: Catalog?, ingredients: any IngredientCatalog = BundledIngredientCatalog.shared,
    drawn: Bool = false
  ) {
    var items: [IngredientKey: CatalogItem] = [:]
    var names: [String: CatalogItem] = [:]
    var preferredItems: Set<CatalogItemID> = []
    for item in catalog?.items ?? [] {
      let preferred =
        drawn ? item.category == .produce : CatalogThumbnails.url(for: item) != nil
      if preferred { preferredItems.insert(item.id) }
      func outranks(_ current: CatalogItem?) -> Bool {
        guard let current else { return true }
        return preferred && !preferredItems.contains(current.id)
      }
      for name in [item.name] + item.ingredients {
        let normalized = BundledIngredientCatalog.normalize(name)
        if outranks(names[normalized]) { names[normalized] = item }
        let keys = ingredients.keys(forIngredient: name)
        if keys.count == 1, let key = keys.first, !ingredients.isStaple(key),
          outranks(items[key])
        {
          items[key] = item
        }
      }
    }
    // Produce without art of its own (painted style): show what it makes (lemons → the lemon juice bottle).
    let graph = IngredientGraph.bundled
    let byID = Dictionary(uniqueKeysWithValues: (catalog?.items ?? []).map { ($0.id, $0) })
    for info in graph.vocabulary.ingredients
    where !(items[info.id].map { preferredItems.contains($0.id) } ?? false) {
      let made = graph.derivations(using: info.id).filter { $0.from.count == 1 }.map(\.yields)
      let candidates = made.flatMap { graph.vocabulary.info($0)?.items ?? [] }
      let id = candidates.first(where: preferredItems.contains) ?? candidates.first
      if let id, let item = byID[id] { items[info.id] = item }
    }
    self.items = items
    namedItems = names
    self.ingredients = ingredients
  }

  func item(named name: String) -> CatalogItem? {
    if let exact = namedItems[BundledIngredientCatalog.normalize(name)] { return exact }
    let keys = ingredients.keys(forIngredient: name)
    return keys.count == 1 ? keys.first.flatMap { items[$0] } : nil
  }
}

struct IngredientCatalogThumbnail: View {
  let item: CatalogItem?

  var body: some View {
    Group {
      if let item {
        CatalogThumbnailView(item: item, height: IngredientArtworkIndex.height)
      } else {
        Image(systemName: "basket")
          .font(.title2)
          .foregroundStyle(Color.textSecondary)
      }
    }
    .frame(width: 52, height: IngredientArtworkIndex.height)
    .accessibilityHidden(true)
  }
}
