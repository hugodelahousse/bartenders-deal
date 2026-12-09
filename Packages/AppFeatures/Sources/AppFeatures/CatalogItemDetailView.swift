import CatalogKit
import RecipeKit
import SwiftUI

enum CatalogData {
  static let bundled = try? Catalog.bundled()

  static func recipes(using item: CatalogItem, catalog: Catalog, recipes: [Recipe]) -> [Recipe] {
    var matches: [String: Bool] = [:]
    return recipes.filter { recipe in
      recipe.ingredients.contains { ingredient in
        if let match = matches[ingredient.name] { return match }
        let match = catalog.items(forIngredient: ingredient.name).contains { $0.id == item.id }
        matches[ingredient.name] = match
        return match
      }
    }
  }
}

struct CatalogRecipeContext {
  let catalog: Catalog
  let recipes: [Recipe]

  func detail(for item: CatalogItem) -> CatalogItemDetailView {
    CatalogItemDetailView(item: item, catalog: catalog, recipes: recipes)
  }
}

extension EnvironmentValues {
  @Entry var catalogRecipeContext: CatalogRecipeContext? = nil
}

extension View {
  func catalogRecipeDestinations(catalog: Catalog? = CatalogData.bundled, recipes: [Recipe])
    -> some View
  {
    let context = catalog.map { CatalogRecipeContext(catalog: $0, recipes: recipes) }
    return
      self
      .cardNavigationDestination(for: Recipe.self) {
        RecipeDetailView(recipe: $0)
          .environment(\.catalogRecipeContext, context)
      }
      .cardNavigationDestination(for: CatalogItem.self) { context?.detail(for: $0) }
      .environment(\.catalogRecipeContext, context)
  }
}

struct CatalogItemDetailView: View {
  let item: CatalogItem
  private let subcategory: String
  private let relatedRecipes: [Recipe]

  init(item: CatalogItem, catalog: Catalog, recipes: [Recipe]) {
    self.item = item
    subcategory =
      catalog.info(for: item.category)?.subcategories.first { $0.id == item.subcategory }?.name
      ?? item.subcategory
    relatedRecipes = CatalogData.recipes(using: item, catalog: catalog, recipes: recipes)
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.xl) {
        CatalogThumbnailView(item: item)
          .clipShape(.rect(cornerRadius: Theme.Radius.heroCard))
        itemDescription
        if !item.references.isEmpty { references }
        recipes
      }
      .padding(.horizontal, Theme.Space.textInset)
      .padding(.vertical, Theme.Space.xl)
    }
    .background(Color.dsBackground)
    .navigationTitle(item.name)
    .navigationBarTitleDisplayMode(.inline)
  }

  private var itemDescription: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      Text(subcategory)
        .textStyle(.eyebrow)
        .foregroundStyle(Color.accent)
      Text(item.name)
        .textStyle(.display)
        .foregroundStyle(Color.textPrimary)
        .accessibilityAddTraits(.isHeader)
      if let abv = item.abv {
        Text("\(abv / 100, format: .percent.precision(.fractionLength(0...1))) ABV")
          .textStyle(.label)
          .foregroundStyle(Color.textSecondary)
      }
      Text(item.summary)
        .textStyle(.body)
        .foregroundStyle(Color.textPrimary)
    }
  }

  private var references: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      SectionHeader("Reference Products")
      ForEach(item.references, id: \.self) { reference in
        Text(reference)
          .textStyle(.body)
          .foregroundStyle(Color.textSecondary)
      }
    }
  }

  private var recipes: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      SectionHeader("Used In")
      if relatedRecipes.isEmpty {
        Text("No recipes in the library use this item.")
          .textStyle(.body)
          .foregroundStyle(Color.textSecondary)
      }
      ForEach(relatedRecipes) { recipe in
        NavigationLink(value: recipe) {
          HStack(spacing: Theme.Space.m) {
            Text(recipe.name)
              .textStyle(.label)
              .foregroundStyle(Color.textPrimary)
            Spacer()
            Image(systemName: "chevron.right")
              .foregroundStyle(Color.textSecondary)
              .accessibilityHidden(true)
          }
          .frame(minHeight: Theme.Size.iconButton)
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("catalog.recipe.\(recipe.id)")
      }
    }
  }
}

struct CatalogItemRoute: View {
  let id: CatalogItemID

  var body: some View {
    NavigationStack {
      if let catalog = Fixtures.catalog, let item = catalog.item(id) {
        let recipes = Fixtures.library.recipes
        CatalogItemDetailView(item: item, catalog: catalog, recipes: recipes)
          .catalogRecipeDestinations(catalog: catalog, recipes: recipes)
      } else {
        ContentUnavailableView("Item unavailable", systemImage: "shippingbox")
      }
    }
    .environment(\.recipeBook, Fixtures.makeEmptyBook())
    .defaultAppStorage(DetailRoute.defaults(unit: .ml))
  }
}
