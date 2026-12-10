import CatalogKit
import SwiftUI

@MainActor
struct IngredientArtworkIndex {
  static let height: CGFloat = 58
  static let bundled = Self(catalog: CatalogData.bundled)

  let items: [IngredientKey: CatalogItem]
  private let namedItems: [String: CatalogItem]
  private let ingredients: any IngredientCatalog

  init(catalog: Catalog?, ingredients: any IngredientCatalog = BundledIngredientCatalog.shared) {
    var items: [IngredientKey: CatalogItem] = [:]
    var names: [String: CatalogItem] = [:]
    var illustratedItems: Set<CatalogItemID> = []
    for item in catalog?.items ?? [] {
      let hasArtwork = CatalogThumbnails.url(for: item) != nil
      if hasArtwork { illustratedItems.insert(item.id) }
      func outranks(_ current: CatalogItem?) -> Bool {
        guard let current else { return true }
        return hasArtwork && !illustratedItems.contains(current.id)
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
    // Produce has no bottle art: show what it makes (lemons → the lemon juice bottle).
    let graph = IngredientGraph.bundled
    let byID = Dictionary(uniqueKeysWithValues: (catalog?.items ?? []).map { ($0.id, $0) })
    for info in graph.vocabulary.ingredients
    where !(items[info.id].map { illustratedItems.contains($0.id) } ?? false) {
      let made = graph.derivations(using: info.id).filter { $0.from.count == 1 }.map(\.yields)
      let candidates = made.flatMap { graph.vocabulary.info($0)?.items ?? [] }
      let id = candidates.first(where: illustratedItems.contains) ?? candidates.first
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
