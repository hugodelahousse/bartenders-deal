import CatalogKit
import RecipeKit
import SwiftUI

/// The shopping list, taken to the shop: what to buy, why (the drinks each bottle makes possible
/// at the current bar), what to look for on the shelf, and a tick for what's in the basket. "Add
/// to bar" moves the ticked bottles into the current bar and off the list. Below, a few bottles
/// worth adding ("Buy next", the bar's best one-ingredient-away unlocks).
///
/// Opened from the cart in Recipes' and Ingredients' headers, and from the list's row on
/// Ingredients.
struct ShoppingListView: View {
  let model: MyBarModel
  let list: ShoppingList
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Namespace private var cardNamespace
  @State private var confirmingClear = false

  var body: some View {
    NavigationStack {
      List {
        if list.isEmpty {
          EmptyState(
            "Nothing to buy", systemImage: "cart",
            message: "Tap the cart on a drink that's missing something, and the bottle lands here."
          )
          .padding(.vertical, Theme.Space.l)
          .pageListChrome()
          .accessibilityIdentifier("shopping.empty")
        } else {
          summary
          section("To buy", list.toBuy)
          section("In the basket", list.inBasket)
        }
        suggestions
      }
      .pageList()
      .navigationTitle("Shopping list")
      .toolbarTitleDisplayMode(.inlineLarge)
      .toolbar { toolbar }
      .safeAreaInset(edge: .bottom) { checkOutBar }
      .catalogRecipeDestinations(recipes: model.recipes)
      .confirmationDialog(
        "Clear the shopping list?", isPresented: $confirmingClear, titleVisibility: .visible
      ) {
        Button("Clear \(itemCount(list.items.count))", role: .destructive) {
          withAnimation(motion) { list.clear() }
        }
      }
    }
    // Pages pushed from here (an ingredient's) see the same bar and list.
    .environment(\.bars, model.bars)
    .environment(list)
    .sensoryFeedback(.selection, trigger: list.basket)
    .sensoryFeedback(.success, trigger: list.items.count) { old, new in new < old && old > 0 }
  }

  private var motion: Animation {
    Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
  }

  /// The title and its controls in the title's area, as on Recipes and Ingredients: share, more,
  /// close.
  @ToolbarContentBuilder private var toolbar: some ToolbarContent {
    ToolbarItem(placement: .largeTitle) {
      HStack(spacing: Theme.Space.s) {
        Text("Shopping list")
          .textStyle(.display)
          .lineLimit(1)
          .minimumScaleFactor(0.7)
          .accessibilityAddTraits(.isHeader)
        Spacer(minLength: Theme.Space.s)
        if !list.toBuy.isEmpty {
          ShareLink(item: shareText, subject: Text("Shopping list")) {
            GlassIconLabel(systemImage: "square.and.arrow.up")
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Share list")
          .accessibilityIdentifier("shopping.share")
        }
        if !list.isEmpty {
          Menu {
            if !list.basket.isEmpty {
              Button("Untick all", systemImage: "circle") {
                withAnimation(motion) { list.untickAll() }
              }
            }
            Button("Clear list", systemImage: "trash", role: .destructive) {
              confirmingClear = true
            }
          } label: {
            GlassIconLabel(systemImage: "ellipsis")
          }
          .accessibilityLabel("More")
          .accessibilityIdentifier("shopping.more")
        }
        GlassIconButton("Done", systemImage: "xmark") { dismiss() }
          .accessibilityIdentifier("shopping.done")
      }
      .padding(.leading, Theme.Space.xs)
    }
  }

  // MARK: Summary

  /// What the whole list does for the current bar: "Everything here lets you make 11 more drinks
  /// at Home."
  @ViewBuilder private var summary: some View {
    let newDrinks = Self.newlyMakeable(model.improvements(adding: Set(list.items))).count
    let bar = model.bars.current.title
    Text(
      newDrinks == 0
        ? "For \(bar)."
        : list.items.count == 1
          ? "It lets you make \(moreDrinks(newDrinks)) at \(bar)."
          : "Everything here lets you make \(moreDrinks(newDrinks)) at \(bar)."
    )
    .textStyle(.body)
    .foregroundStyle(.textSecondary)
    .contentTransition(.numericText())
    .pageListChrome()
    .accessibilityIdentifier("shopping.summary")
  }

  // MARK: Items

  @ViewBuilder private func section(_ title: String, _ keys: [IngredientKey]) -> some View {
    if !keys.isEmpty {
      Section {
        ForEach(keys, id: \.self) { key in
          row(key)
        }
      } header: {
        SectionHeader(title, detail: "\(keys.count)").pageListSectionHeader()
      }
    }
  }

  /// A bottle: its art, name, the drinks it's for and what to look for; a tap opens its page, the
  /// circle on the right ticks it into the basket.
  private func row(_ key: IngredientKey) -> some View {
    let item = model.item(for: key)
    let inBasket = list.isInBasket(key)
    let name = model.name(key)
    let reason = reason(for: key)
    let hint = item.flatMap(\.shoppingHint)
    let label = HStack(spacing: Theme.Space.m) {
      IngredientCatalogThumbnail(
        item: IngredientArtworkIndex.forStyle(Appearance.shared.current).items[key]
      )
      .opacity(inBasket ? 0.5 : 1)
      VStack(alignment: .leading, spacing: Theme.Space.xxs) {
        Text(name)
          .textStyle(.ingredient)
          .foregroundStyle(inBasket ? Color.textSecondary : Color.textPrimary)
          .strikethrough(inBasket, color: .textSecondary)
        if let reason {
          Text(reason).textStyle(.meta).foregroundStyle(.textSecondary).lineLimit(2)
        }
        if let hint, !inBasket {
          Text(hint).textStyle(.meta).foregroundStyle(.textTertiary).lineLimit(2)
        }
      }
      .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
      Spacer(minLength: Theme.Space.xs)
    }
    .contentShape(.rect)
    return HStack(spacing: 0) {
      if let item {
        CardNavigationLink(value: item, namespace: cardNamespace) { label }
          .accessibilityElement(children: .combine)
          .accessibilityHint("Opens its page")
          .accessibilityIdentifier("shopping.item.\(key.rawValue)")
      } else {
        label.accessibilityElement(children: .combine)
      }
      Button {
        withAnimation(motion) { list.toggleBasket(key) }
      } label: {
        Image(systemName: inBasket ? "checkmark.circle.fill" : "circle")
          .font(.title2)
          .foregroundStyle(inBasket ? Color.accent : Color.textSecondary)
          .contentTransition(.symbolEffect(.replace))
          .padding(.trailing, Theme.Space.xs)
          .frame(width: Theme.Size.iconButton + Theme.Space.l, alignment: .trailing)
          .frame(maxHeight: .infinity)
          .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(name) in the basket")
      .accessibilityValue(inBasket ? "Ticked" : "Not ticked")
      .accessibilityAddTraits(.isToggle)
      .accessibilityIdentifier("shopping.tick.\(key.rawValue)")
    }
    .padding(.leading, Theme.Space.xs)
    .pageListRow()
    .listRowInsets(.vertical, Theme.Space.xs)
    .swipeActions(edge: .leading) {
      Button(inBasket ? "Untick" : "Got it", systemImage: inBasket ? "circle" : "checkmark") {
        withAnimation(motion) { list.toggleBasket(key) }
      }
      .tint(.accent)
    }
    .swipeActions(edge: .trailing) {
      Button("Remove", systemImage: "cart.badge.minus", role: .destructive) {
        withAnimation(motion) { list.remove(key) }
      }
    }
    .contextMenu {
      Button("Add to \(model.bars.current.title) now", systemImage: "plus.circle") {
        withAnimation(motion) {
          model.bar.insert(key)
          list.remove(key)
        }
      }
      Button("Remove from list", systemImage: "cart.badge.minus", role: .destructive) {
        withAnimation(motion) { list.remove(key) }
      }
    }
  }

  /// "For Negroni, Americano and 3 more" (the drinks it alone makes possible at the current
  /// bar), else "No substitute needed in Spritz", else "Gets 4 drinks closer", else "In 6 drinks".
  private func reason(for key: IngredientKey) -> String? {
    let improvements = model.improvements(adding: [key])
    let names = Self.newlyMakeable(improvements).map(\.after.recipe.name)
    if !names.isEmpty { return "For " + Self.shortList(names) }
    let upgraded = improvements.filter { $0.after.canMake && !$0.before.canMake }
    if !upgraded.isEmpty {
      return "No substitute needed in " + Self.shortList(upgraded.map(\.after.recipe.name))
    }
    if !improvements.isEmpty { return "Gets \(drinkCount(improvements.count)) closer" }
    guard let item = model.item(for: key), let catalog = CatalogData.bundled else { return nil }
    let uses = CatalogData.recipes(using: item, catalog: catalog, recipes: model.recipes).count
    return uses == 0 ? nil : "In \(drinkCount(uses))"
  }

  // MARK: Suggestions

  /// The bar's best one-ingredient-away bottles that aren't on the list yet.
  @ViewBuilder private var suggestions: some View {
    let unlocks = model.results.unlocks
      .filter { !list.contains($0.requirement.purchaseKey) }
      .prefix(list.isEmpty ? 6 : 4)
    if !unlocks.isEmpty {
      Section {
        ForEach(Array(unlocks), id: \.requirement) { unlock in
          suggestion(unlock.requirement, count: unlock.count)
        }
      } header: {
        SectionHeader("Buy next").pageListSectionHeader()
      }
    }
  }

  private func suggestion(_ requirement: BarRequirement, count: Int) -> some View {
    let key = requirement.purchaseKey
    let name = model.name(key)
    return HStack(spacing: Theme.Space.m) {
      IngredientCatalogThumbnail(
        item: IngredientArtworkIndex.forStyle(Appearance.shared.current).items[key])
      VStack(alignment: .leading, spacing: Theme.Space.xxs) {
        Text(name).textStyle(.ingredient).foregroundStyle(.textPrimary)
        Text("Unlocks \(drinkCount(count))").textStyle(.meta).foregroundStyle(.textSecondary)
      }
      .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
      Spacer(minLength: Theme.Space.xs)
      Button {
        withAnimation(motion) { list.add(key) }
      } label: {
        Image(systemName: "cart.badge.plus")
          .font(.body.weight(.semibold))
          .foregroundStyle(Color.textSecondary)
          .padding(.trailing, Theme.Space.xs)
          .frame(width: Theme.Size.iconButton + Theme.Space.l, alignment: .trailing)
          .frame(maxHeight: .infinity)
          .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityLabel("Add \(name) to the shopping list")
      .accessibilityIdentifier("shopping.add.\(key.rawValue)")
    }
    .padding(.leading, Theme.Space.xs)
    .pageListRow()
    .listRowInsets(.vertical, Theme.Space.xs)
  }

  // MARK: Check out

  /// "Add 2 to Home": the ticked bottles go into the current bar and off the list.
  @ViewBuilder private var checkOutBar: some View {
    let ticked = list.inBasket
    if !ticked.isEmpty {
      Button {
        withAnimation(motion) {
          model.bar.formUnion(list.checkOut())
        }
      } label: {
        Label(
          "Add \(ticked.count == 1 ? model.name(ticked[0]) : "\(ticked.count) bottles") to \(model.bars.current.title)",
          systemImage: "checkmark")
      }
      .buttonStyle(.primaryAction)
      .padding(.horizontal, Theme.Space.gutter)
      .padding(.bottom, Theme.Space.s)
      .accessibilityIdentifier("shopping.checkout")
      .transition(.move(edge: .bottom).combined(with: .opacity))
    }
  }

  // MARK: Text

  private var shareText: String {
    list.text(name: model.name) { key in
      model.item(for: key).flatMap { $0.commonBrands.first.map { "e.g. \($0)" } }
    }
  }

  private func drinkCount(_ count: Int) -> String {
    count == 1 ? "1 drink" : "\(count) drinks"
  }

  private func moreDrinks(_ count: Int) -> String {
    count == 1 ? "1 more drink" : "\(count) more drinks"
  }

  private func itemCount(_ count: Int) -> String {
    count == 1 ? "1 item" : "\(count) items"
  }

  /// Drinks the bar couldn't make before, even with a substitute, and can after.
  static func newlyMakeable(_ improvements: [BarIndex.Improvement]) -> [BarIndex.Improvement] {
    improvements.filter { $0.after.canMakeWithSubstitutes && !$0.before.canMakeWithSubstitutes }
  }

  /// "Negroni", "Negroni and Americano", "Negroni, Americano and 3 more".
  static func shortList(_ names: [String]) -> String {
    switch names.count {
    case 0: ""
    case 1: names[0]
    case 2: "\(names[0]) and \(names[1])"
    case 3: "\(names[0]), \(names[1]) and \(names[2])"
    default: "\(names[0]), \(names[1]) and \(names.count - 2) more"
    }
  }
}

extension CatalogItem {
  /// Common bottlings, when the choice matters: none for limes or sugar, and none for an item
  /// that is itself the brand (Campari's only reference is "Campari").
  var commonBrands: [String] {
    let name = BrowseItem.fold(self.name)
    if references.count == 1, let only = references.first {
      let reference = BrowseItem.fold(only)
      if reference.contains(name) || name.contains(reference) { return [] }
    }
    return references
  }

  /// What to look for on the shop's shelf: the catalog's advice, else a couple of usual bottles.
  var shoppingHint: String? {
    if let lookFor { return lookFor }
    let brands = commonBrands.prefix(2)
    return brands.isEmpty ? nil : "e.g. " + brands.joined(separator: ", ")
  }
}

/// The cart in a screen's header: opens the shopping list, with how many bottles are on it.
struct ShoppingCartButton: View {
  let list: ShoppingList
  let action: () -> Void

  var body: some View {
    let count = list.toBuy.count
    GlassIconButton(
      count == 0 ? "Shopping list" : "Shopping list, \(count) to buy", systemImage: "cart",
      action: action
    )
    .overlay(alignment: .topTrailing) {
      if count > 0 {
        Text("\(count)")
          .font(.caption2.weight(.bold))
          .monospacedDigit()
          .foregroundStyle(.white)
          .padding(.horizontal, 5)
          .frame(minWidth: 18, minHeight: 18)
          .background(Capsule().fill(Color.accent))
          .offset(x: 4, y: -4)
          .contentTransition(.numericText())
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
    }
    .animation(Theme.Motion.snappy, value: count)
    .accessibilityIdentifier("shopping.open")
  }
}
