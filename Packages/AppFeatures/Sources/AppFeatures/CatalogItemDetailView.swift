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
  private let relatedRecipes: [Recipe]
  /// The bar keys this item stocks (`cat.spices` → nutmeg, cloves…).
  private let keys: [IngredientKey]
  private let relations: CatalogItemRelations
  private let index: BarIndex
  @Environment(\.bars) private var bars
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  /// How many unlocked drinks the page lists before "and N more".
  static let unlockLimit = 8

  init(item: CatalogItem, catalog: Catalog, recipes: [Recipe], matcher: BarMatcher = .init()) {
    self.item = item
    subcategory =
      catalog.info(for: item.category)?.subcategories.first { $0.id == item.subcategory }?.name
      ?? item.subcategory
    relatedRecipes = CatalogData.recipes(using: item, catalog: catalog, recipes: recipes)
    keys = matcher.graph.vocabulary.keys(forItem: item.id)
    relations = CatalogItemRelations(keys: keys, graph: matcher.graph)
    index = matcher.index(recipes)
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.xl) {
        CatalogThumbnailView(item: item)
          .clipShape(.rect(cornerRadius: Theme.Radius.heroCard))
        itemDescription
        if !brands.isEmpty || item.lookFor != nil { brandsSection }
        if let bars, !keys.isEmpty { unlocks(at: bars) }
        if !relations.makes.isEmpty { makes }
        if !relations.standsIn.isEmpty { standsIn }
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

  /// Common bottlings, when the choice matters: none for limes or sugar, and none for an item
  /// that is itself the brand (Campari's only reference is "Campari").
  var brands: [String] {
    let name = BrowseItem.fold(item.name)
    if item.references.count == 1, let only = item.references.first {
      let reference = BrowseItem.fold(only)
      if reference.contains(name) || name.contains(reference) { return [] }
    }
    return item.references
  }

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

  /// The item at the current bar: whether you own it (a toggle), then the drinks it's behind.
  /// Owned, those you can make because of it; not owned, what adding it would unlock, through
  /// derivations and substitutes.
  private func unlocks(at bars: BarStore) -> some View {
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
    // Owned: what the bar would lose without it, i.e. what adding it back brings.
    let all = index.improvements(
      adding: Set(keys), to: owned ? bar.ingredients.subtracting(keys) : bar.ingredients)
    // Drinks it makes possible or better; the rest only get closer.
    let improvements = all.filter(\.after.canMakeWithSubstitutes)
    let closer = all.count - improvements.count
    return VStack(alignment: .leading, spacing: Theme.Space.s) {
      SectionHeader("At \(bar.title)")
      ownedToggle(owned, bars: bars)
      Group {
        if let madeFrom {
          Text("You can make it from your \(names(madeFrom.from)).")
        } else if owned {
          Text(Self.ownedSummary(improvements))
        } else {
          Text(Self.unlockSummary(improvements, closer: closer))
        }
      }
      .textStyle(.body)
      .foregroundStyle(Color.textSecondary)
      .accessibilityIdentifier("catalog.unlocks.summary")
      ForEach(improvements.prefix(Self.unlockLimit)) { improvement in
        NavigationLink(value: improvement.after.recipe) {
          relationRow(
            improvement.after.recipe.name,
            detail: owned ? Self.ownedDetail(improvement) : Self.unlockDetail(improvement),
            chevron: true)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("catalog.unlocks.\(improvement.id)")
      }
      if improvements.count > Self.unlockLimit {
        Text("and \(improvements.count - Self.unlockLimit) more")
          .textStyle(.meta)
          .foregroundStyle(Color.textSecondary)
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("catalog.bar")
  }

  /// "In your bar" with the same mark as the bar's rows; a tap adds or removes it.
  private func ownedToggle(_ owned: Bool, bars: BarStore) -> some View {
    Button {
      withAnimation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)) {
        if owned {
          bars.currentIngredients.subtract(keys)
        } else {
          bars.currentIngredients.formUnion(keys)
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

  /// "8 of the drinks you can make need it. 2 more would need a substitute without it." Owned
  /// limes, where lemons would stand in: "Without it, 4 of your drinks would need a substitute."
  static func ownedSummary(_ improvements: [BarIndex.Improvement]) -> String {
    let needed = improvements.count { !$0.before.canMakeWithSubstitutes }
    let better = improvements.count - needed
    let drinks = { (n: Int) in n == 1 ? "1 of your drinks" : "\(n) of your drinks" }
    switch (needed, better) {
    case (0, 0): return "None of the drinks you can make need it."
    case (0, _): return "Without it, \(drinks(better)) would need a substitute."
    default:
      let need = needed == 1 ? "1 of your drinks needs it." : "\(drinks(needed)) need it."
      guard better > 0 else { return need }
      return need + " \(better) more would need a substitute without it."
    }
  }

  /// Why an owned item matters to a drink, only when it isn't plain "needs it": "Needs a
  /// substitute without it".
  static func ownedDetail(_ improvement: BarIndex.Improvement) -> String? {
    improvement.before.canMakeWithSubstitutes ? "Needs a substitute without it" : nil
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

  private var makes: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      SectionHeader("Makes")
      ForEach(relations.makes, id: \.self) { derivation in
        relationRow(name(derivation.yields), detail: derivation.how)
      }
    }
  }

  private var standsIn: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      SectionHeader("Stands In For")
      ForEach(relations.standsIn) { relation in
        relationRow(name(relation.target), detail: relation.detail)
      }
    }
  }

  private func relationRow(_ title: String, detail: String?, chevron: Bool = false) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.m) {
      VStack(alignment: .leading, spacing: Theme.Space.xxs) {
        Text(title)
          .textStyle(.label)
          .foregroundStyle(Color.textPrimary)
        if let detail {
          Text(detail)
            .textStyle(.meta)
            .foregroundStyle(Color.textSecondary)
        }
      }
      Spacer()
      if chevron {
        Image(systemName: "chevron.right")
          .foregroundStyle(Color.textSecondary)
          .accessibilityHidden(true)
      }
    }
    .frame(minHeight: Theme.Size.iconButton)
    .contentShape(.rect)
    .accessibilityElement(children: .combine)
  }

  private func name(_ key: IngredientKey) -> String {
    index.matcher.catalog.displayName(of: key)
  }

  private func names(_ keys: [IngredientKey]) -> String {
    let catalog = index.matcher.catalog
    return ListFormatter.localizedString(
      byJoining: keys.filter { !catalog.isStaple($0) }.map(catalog.displayName))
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
    .defaultAppStorage(DetailRoute.defaults(unit: .ml))
  }
}

/// What a catalog item's keys make and stand in for, from the relationship graph.
struct CatalogItemRelations {
  struct StandIn: Identifiable, Hashable {
    let target: IngredientKey
    let score: Double
    /// "Counts as any rum", "Close match · rounder, sweeter".
    let detail: String
    var id: IngredientKey { target }
  }

  /// Derivations that take one of the keys as an input.
  let makes: [Derivation]
  /// What the keys can replace in a recipe (substitutes, and generics they're a kind of), best
  /// first. The keys themselves are left out.
  let standsIn: [StandIn]

  init(keys: [IngredientKey], graph: IngredientGraph) {
    var makes: [Derivation] = []
    for key in keys {
      for d in graph.derivations(using: key) where !makes.contains(d) { makes.append(d) }
    }
    self.makes = makes
    var best: [IngredientKey: StandIn] = [:]
    func offer(_ target: IngredientKey, _ score: Double, _ detail: String) {
      guard !keys.contains(target), score > (best[target]?.score ?? 0) else { return }
      best[target] = StandIn(target: target, score: score, detail: detail)
    }
    for key in keys {
      for s in graph.substitutions(using: key) {
        let label = CoverageText.label(s.fit)
        offer(
          s.target, s.effectiveScore, [label, s.note].compactMap { $0 }.joined(separator: " · "))
      }
      for kind in graph.relationships.kinds where kind.kind == key {
        let score = kind.asParent.defaultScore
        offer(
          kind.parent, score,
          score >= 0.95
            ? "Counts as any \(graph.vocabulary.displayName(of: kind.parent).lowercased())"
            : CoverageText.label(Fit(score: score)))
      }
    }
    standsIn = best.values.sorted {
      $0.score != $1.score ? $0.score > $1.score : $0.target < $1.target
    }
  }
}
