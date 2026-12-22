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

  @MainActor func detail(for item: CatalogItem) -> CatalogItemDetailView {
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
  private let related: [Recipe]
  /// The bar keys this item stocks (`cat.spices` → nutmeg, cloves…).
  private let keys: [IngredientKey]
  private let index: BarIndex
  @Environment(\.bars) private var bars
  @Environment(ShoppingList.self) private var shoppingList: ShoppingList?
  @Environment(\.edits) private var edits
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// Cards zoom into the drink, as in Recipes and Search.
  @Namespace private var cardNamespace

  init(item: CatalogItem, catalog: Catalog, recipes: [Recipe], matcher: BarMatcher = .init()) {
    self.item = item
    subcategory =
      catalog.info(for: item.category)?.subcategories.first { $0.id == item.subcategory }?.name
      ?? item.subcategory
    related = CatalogData.recipes(using: item, catalog: catalog, recipes: recipes)
    keys = matcher.graph.vocabulary.keys(forItem: item.id)
    index = matcher.index(recipes)
  }

  var body: some View {
    GeometryReader { proxy in
      let spread = Spread(size: proxy.pageSize, crease: proxy.crease)
      SpreadView(spread: spread) {
        poster
      } second: {
        page(
          header: spread != .single
            ? .none : proxy.pageSize.width >= Spread.minimumWidth ? .masthead : .stacked)
      }
    }
    .background(Color.dsBackground)
    .navigationTitle(item.name)
    .navigationBarTitleDisplayMode(.inline)
  }

  /// The bottle on a page of its own, opposite what it's for (iPad, an open iPhone Duo).
  private var poster: some View {
    GeometryReader { space in
      VStack(alignment: .leading, spacing: Theme.Space.xl) {
        CatalogThumbnailView(item: item, height: min(460, max(140, space.size.height - 210)))
          .frame(maxWidth: .infinity)
        itemDescription
          .fixedSize(horizontal: false, vertical: true)
          .layoutPriority(1)
      }
      .frame(maxHeight: .infinity)
    }
    .padding(.horizontal, Theme.Space.xxl)
    .padding(.bottom, Theme.Space.xxl)
  }

  private enum Header { case none, stacked, masthead }

  private func page(header: Header) -> some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.xl) {
        switch header {
        case .none:
          EmptyView()
        case .stacked:
          CatalogThumbnailView(item: item)
            .clipShape(.rect(cornerRadius: Theme.Radius.heroCard))
          itemDescription
        case .masthead:
          // A tall or square page (beside the shelf on iPad): the bottle next to its words.
          HStack(spacing: Theme.Space.l) {
            itemDescription.frame(maxWidth: .infinity, alignment: .leading)
            CatalogThumbnailView(item: item, height: 340).frame(maxWidth: .infinity)
          }
        }
        if !brands.isEmpty || item.lookFor != nil { brandsSection }
        if let bars, !keys.isEmpty {
          barSection(bars, asGrid: header != .stacked)
        } else {
          drinks(
            Self.usedInTitle, related.map { ($0, nil) }, id: "catalog.recipe",
            asGrid: header != .stacked)
        }
      }
      .padding(.horizontal, Theme.Space.textInset)
      .padding(.vertical, Theme.Space.xl)
    }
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

  var brands: [String] { item.commonBrands }

  private var brandsSection: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      SectionHeader("Common Brands")
      if let lookFor = item.lookFor {
        Text(lookFor)
          .textStyle(.body)
          .foregroundStyle(Color.textSecondary)
          .padding(.bottom, Theme.Space.xxs)
      }
      ForEach(brands, id: \.self) { brand in
        Text(brand)
          .textStyle(.label)
          .foregroundStyle(Color.textPrimary)
      }
    }
    .accessibilityElement(children: .combine)
  }

  // MARK: Relationships

  static let usedInTitle = "Used In"

  /// The item at the current bar: whether you own it (a toggle), then drinks as cards. Owned, the
  /// drinks the bar makes with it; not owned, the drinks adding it would unlock. Then every other
  /// drink that uses it, closest to makeable first.
  private func barSection(_ bars: BarStore, asGrid: Bool) -> some View {
    let bar = bars.current
    let owned = Set(keys).isSubset(of: bar.ingredients)
    let graph = index.matcher.graph
    let madeFrom =
      owned
      ? nil
      : keys.lazy.compactMap { key -> Derivation? in
        guard
          case .derived(let d) = graph.availability(of: bar.ingredients).source(of: key, in: graph)
        else { return nil }
        return d
      }.first
    let related = Set(self.related.map(\.id))
    let matches = index.results(for: bar.ingredients).all.filter { related.contains($0.id) }
    let drinks: [(recipe: Recipe, meta: String?)]
    let summary: String
    if owned || madeFrom != nil {
      let makeable = matches.filter(\.canMakeWithSubstitutes)
      drinks = makeable.map { ($0.recipe, $0.canMake ? nil : "With a substitute") }
      let you =
        madeFrom.map { "You can make it from your \(names($0.from)). " } ?? ""
      summary =
        you
        + (makeable.isEmpty
          ? "Nothing you can make uses it yet."
          : "You can make \(makeable.count == 1 ? "1 drink" : "\(makeable.count) drinks") with it.")
    } else {
      let all = index.improvements(adding: Set(keys), to: bar.ingredients)
      // Drinks it makes possible or better; the rest only get closer.
      let improvements = all.filter(\.after.canMakeWithSubstitutes)
      drinks = improvements.map {
        let detail = Self.unlockDetail($0)
        return ($0.after.recipe, detail == "Can make" ? nil : detail)
      }
      summary = Self.unlockSummary(improvements, closer: all.count - improvements.count)
    }
    let shown = Set(drinks.map(\.recipe.id))
    let rest: [(recipe: Recipe, meta: String?)] = matches.filter { !shown.contains($0.id) }.map {
      ($0.recipe, CoverageText.resultLine(for: $0, barIsEmpty: bar.ingredients.isEmpty))
    }
    // A Group, so the two sections space like the page's others.
    return Group {
      VStack(alignment: .leading, spacing: Theme.Space.s) {
        SectionHeader("At \(bar.title)")
        ownedToggle(owned, bars: bars)
        if !owned, madeFrom == nil, let shoppingList { shoppingToggle(shoppingList) }
        Text(summary)
          .textStyle(.body)
          .foregroundStyle(Color.textSecondary)
          .accessibilityIdentifier("catalog.unlocks.summary")
        if !drinks.isEmpty {
          cards(drinks, id: "catalog.unlocks", asGrid: asGrid)
            .padding(.top, Theme.Space.xs)
        }
      }
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("catalog.bar")
      self.drinks(
        drinks.isEmpty ? Self.usedInTitle : "Also \(Self.usedInTitle)", rest, id: "catalog.recipe",
        asGrid: asGrid)
    }
  }

  /// A titled carousel of drinks; nothing when there are none.
  @ViewBuilder private func drinks(
    _ title: String, _ drinks: [(recipe: Recipe, meta: String?)], id: String,
    asGrid: Bool
  ) -> some View {
    if !drinks.isEmpty {
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        SectionHeader(title, detail: "\(drinks.count)")
        cards(drinks, id: id, asGrid: asGrid)
      }
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("\(id)s")
    }
  }

  /// Recipe cards; a tap opens the drink. On a phone, a row that scrolls sideways, edge to edge;
  /// with more room, all of them.
  @ViewBuilder private func cards(
    _ drinks: [(recipe: Recipe, meta: String?)], id: String, asGrid: Bool
  ) -> some View {
    if asGrid {
      LazyVGrid(
        columns: [
          GridItem(.adaptive(minimum: 140), spacing: Theme.Space.cardGap, alignment: .top)
        ],
        spacing: Theme.Space.cardGap
      ) {
        ForEach(drinks, id: \.recipe.id) { card($0, id: id) }
      }
    } else {
      ScrollView(.horizontal) {
        LazyHStack(spacing: Theme.Space.cardGap) {
          ForEach(drinks, id: \.recipe.id) { card($0, id: id).frame(width: Self.cardWidth) }
        }
        .padding(.horizontal, Theme.Space.textInset)
      }
      .scrollIndicators(.hidden)
      .padding(.horizontal, -Theme.Space.textInset)
    }
  }

  private func card(_ drink: (recipe: Recipe, meta: String?), id: String) -> some View {
    CardNavigationLink(value: drink.recipe, namespace: cardNamespace) {
      RecipeCard(drink.recipe.name, artwork: .recipe(drink.recipe), meta: drink.meta)
        .cardZoomSource(drink.recipe.id, in: cardNamespace)
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("\(id).\(drink.recipe.id)")
  }

  /// As wide as Explore's cards.
  static let cardWidth: CGFloat = 168

  /// "In your bar" with the same mark as the bar's rows; a tap adds or removes it.
  private func ownedToggle(_ owned: Bool, bars: BarStore) -> some View {
    Button {
      withAnimation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)) {
        edits.perform(
          owned
            ? "Took \(item.name) out of \(bars.current.title)"
            : "Added \(item.name) to \(bars.current.title)"
        ) {
          if owned {
            bars.currentIngredients.subtract(keys)
          } else {
            bars.currentIngredients.formUnion(keys)
          }
        }
      }
    } label: {
      HStack(spacing: Theme.Space.m) {
        Text(owned ? "In your bar" : "Not in your bar")
          .textStyle(.label)
          .foregroundStyle(Color.textPrimary)
        Spacer(minLength: Theme.Space.xs)
        OwnedMark(isOwned: owned)
      }
      .frame(minHeight: Theme.Size.iconButton)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .sensoryFeedback(.selection, trigger: owned)
    .accessibilityLabel(item.name)
    .accessibilityValue(owned ? "Owned" : "Not owned")
    .accessibilityAddTraits(.isToggle)
    .accessibilityIdentifier("catalog.owned")
  }

  /// What you'd buy for this item (limes for lime juice), for the shopping list.
  private var purchaseKeys: [IngredientKey] {
    let catalog = index.matcher.catalog
    var seen: Set<IngredientKey> = []
    return keys.map(catalog.purchaseKey).filter { seen.insert($0).inserted }
  }

  /// "Add to shopping list" under the bar toggle, for an item the bar doesn't have.
  private func shoppingToggle(_ list: ShoppingList) -> some View {
    let keys = purchaseKeys
    let listed = !keys.isEmpty && keys.allSatisfy(list.contains)
    return Button {
      withAnimation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)) {
        edits.perform(
          listed ? "Removed \(item.name) from your list" : "Added \(item.name) to your list"
        ) {
          if listed { list.remove(keys) } else { keys.forEach(list.add) }
        }
      }
    } label: {
      HStack(spacing: Theme.Space.m) {
        Text(listed ? "On your shopping list" : "Add to shopping list")
          .textStyle(.label)
          .foregroundStyle(Color.textPrimary)
        Spacer(minLength: Theme.Space.xs)
        Image(systemName: listed ? "cart.fill" : "cart.badge.plus")
          .font(.title3)
          .foregroundStyle(listed ? Color.accent : Color.textSecondary)
          .contentTransition(.symbolEffect(.replace))
          .accessibilityHidden(true)
      }
      .frame(minHeight: Theme.Size.iconButton)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .sensoryFeedback(.selection, trigger: listed)
    .accessibilityLabel("On your shopping list")
    .accessibilityValue(listed ? "Yes" : "No")
    .accessibilityAddTraits(.isToggle)
    .accessibilityIdentifier("catalog.shop")
  }

  /// "Adding it lets you make 9 more drinks (3 with substitutes) and means 2 drinks no longer need
  /// a substitute. 12 more get closer." New drinks weren't makeable before.
  static func unlockSummary(_ improvements: [BarIndex.Improvement], closer: Int) -> String {
    let new = improvements.filter { !$0.before.canMakeWithSubstitutes }
    let better = improvements.count - new.count
    let subs = new.count { !$0.after.canMake }
    var parts: [String] = []
    if !new.isEmpty {
      let drinks = new.count == 1 ? "1 more drink" : "\(new.count) more drinks"
      let with =
        subs == 0 ? "" : subs == new.count ? " with substitutes" : " (\(subs) with substitutes)"
      parts.append("lets you make \(drinks)\(with)")
    }
    if better > 0 {
      parts.append(
        "means \(better == 1 ? "1 drink no longer needs" : "\(better) drinks no longer need")"
          + " a substitute")
    }
    let closerText =
      closer == 0 ? "" : " \(closer == 1 ? "1 more gets" : "\(closer) more get") closer."
    guard !parts.isEmpty else {
      return closer == 0
        ? "Adding it wouldn't change what you can make."
        : "No new drinks yet, but \(closer == 1 ? "1 gets" : "\(closer) get") closer."
    }
    return "Adding it \(parts.joined(separator: " and ")).\(closerText)"
  }

  /// "Can make", "Can make with a substitute", "No substitute needed", "One ingredient away".
  static func unlockDetail(_ improvement: BarIndex.Improvement) -> String {
    let upgraded = improvement.before.canMakeWithSubstitutes
    return switch improvement.after.tier {
    case .makeable: upgraded ? "No substitute needed" : "Can make"
    case .substitutes: upgraded ? "A better substitute" : "Can make with a substitute"
    case .missing(let n): n == 1 ? "One ingredient away" : "\(n) ingredients away"
    }
  }

  private func names(_ keys: [IngredientKey]) -> String {
    let catalog = index.matcher.catalog
    return ListFormatter.localizedString(
      byJoining: keys.filter { !catalog.isStaple($0) }.map(catalog.displayName))
  }

}

#if DEBUG || AUTOMATION
struct CatalogItemRoute: View {
  let id: CatalogItemID
  /// For the "At Home" section: what the item would unlock.
  var bars: BarStore?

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
    .environment(\.bars, bars)
    .environment(ShoppingList.preview())
    .defaultAppStorage(DetailRoute.defaults(unit: .ml))
  }
}
#endif
