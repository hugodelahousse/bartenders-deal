import CatalogKit
import RecipeKit
import SwiftUI

struct CatalogShelf: Identifiable {
  let category: CategoryInfo
  let items: [CatalogItem]

  var id: CatalogCategory { category.id }

  static func shelves(in catalog: Catalog, category: CatalogCategory? = nil) -> [Self] {
    catalog.categories.compactMap { info in
      guard category == nil || info.id == category else { return nil }
      return Self(category: info, items: catalog.items(in: info.id))
    }
  }
}

struct CatalogBrowseView: View {
  let catalog: Catalog?
  let category: CatalogCategory?
  let recipes: [Recipe]

  init(
    catalog: Catalog? = CatalogData.bundled, category: CatalogCategory? = nil, recipes: [Recipe]
  ) {
    self.catalog = catalog
    self.category = category
    self.recipes = recipes
  }

  var body: some View {
    NavigationStack {
      CatalogBrowseContent(catalog: catalog, category: category, recipes: recipes)
    }
  }
}

struct CatalogBrowseContent: View {
  let catalog: Catalog?
  let category: CatalogCategory?
  let recipes: [Recipe]

  var body: some View {
    if let catalog {
      CatalogShelves(catalog: catalog, category: category)
        .navigationDestination(for: CatalogCategory.self) { category in
          CatalogShelves(catalog: catalog, category: category)
        }
        .catalogRecipeDestinations(catalog: catalog, recipes: recipes)
    } else {
      ContentUnavailableView("Catalog unavailable", systemImage: "shippingbox")
        .navigationTitle("Catalog")
    }
  }
}

private struct CatalogShelves: View {
  let catalog: Catalog
  let category: CatalogCategory?
  @Namespace private var cardNamespace
  @Environment(\.dynamicTypeSize) private var typeSize

  private var columns: [GridItem] {
    Array(
      repeating: GridItem(.flexible(), spacing: Theme.Space.cardGap, alignment: .top),
      count: typeSize.isAccessibilitySize ? 1 : 2)
  }

  var body: some View {
    ScrollView {
      LazyVGrid(columns: columns, spacing: Theme.Space.cardGap) {
        ForEach(CatalogShelf.shelves(in: catalog, category: category)) { shelf in
          Section {
            ForEach(shelf.items) { item in
              CardNavigationLink(value: item, namespace: cardNamespace) { catalogCard(item) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("catalog.item.\(item.id)")
            }
          } header: {
            shelfHeader(shelf.category)
          }
        }
      }
      .padding(.horizontal, Theme.Space.gutter)
      .padding(.bottom, Theme.Space.xxl)
    }
    .background(Color.dsBackground)
    .navigationTitle(category.flatMap { catalog.info(for: $0)?.name } ?? "Catalog")
  }

  @ViewBuilder
  private func shelfHeader(_ info: CategoryInfo) -> some View {
    if category == nil {
      NavigationLink(value: info.id) {
        HStack(spacing: Theme.Space.s) {
          SectionHeader(info.name)
          Image(systemName: "chevron.right")
            .foregroundStyle(Color.textSecondary)
            .accessibilityHidden(true)
        }
        .frame(minHeight: Theme.Size.iconButton)
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .padding(.top, Theme.Space.l)
    } else {
      Text(info.summary)
        .textStyle(.body)
        .foregroundStyle(Color.textSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Theme.Space.m)
    }
  }

  private func catalogCard(_ item: CatalogItem) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      CatalogThumbnailView(item: item)
      Text(item.name)
        .textStyle(.cardTitle)
        .foregroundStyle(Color.textPrimary)
        .padding(.horizontal, Theme.Space.m)
        .padding(.bottom, Theme.Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .background(Color.dsSurface, in: .rect(cornerRadius: Theme.Radius.surface))
    .clipShape(.rect(cornerRadius: Theme.Radius.surface))
    .contentShape(.rect(cornerRadius: Theme.Radius.surface))
    .accessibilityElement(children: .combine)
  }
}
