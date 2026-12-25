import CatalogKit
import RecipeKit
import SwiftUI

/// The shopping list, taken to the shop: what to buy, why (the drinks each bottle makes possible
/// at the current bar), what to look for on the shelf, and a tick for what's in the basket. "Add
/// to bar" moves the ticked bottles into the current bar and off the list. Below, a few bottles
/// worth adding ("Buy next", the bar's best one-ingredient-away unlocks).
///
/// Pushed from the list's row at the top of Ingredients, in Ingredients' own navigation stack
/// (not a sheet: a bottle's page zooms out of its row, and the zoom doesn't work in a sheet).
struct ShoppingListView: View {
  let model: MyBarModel
  let list: ShoppingList
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.edits) private var edits
  @Namespace private var cardNamespace
  @State private var confirmingClear = false

  var body: some View {
    List {
      if list.isEmpty {
        EmptyState(
          String(localized: "Nothing to buy", comment: "Empty shopping list"),
          message: String(
            localized:
              "Tap the cart on a drink that's missing something, and the bottle lands here.")
        )
        .padding(.vertical, Theme.Space.l)
        .pageListChrome()
        .accessibilityIdentifier("shopping.empty")
      } else {
        summary
        section(
          String(localized: "To buy", comment: "Shopping list section: not yet ticked"),
          list.toBuy)
        section(
          String(localized: "In the basket", comment: "Shopping list section: ticked"),
          list.inBasket)
      }
      suggestions
    }
    .pageList()
    .readableRows()
    .navigationTitle("Shopping list")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar { toolbar }
    .safeAreaInset(edge: .bottom) { checkOutBar }
    .confirmationDialog(
      "Clear the shopping list?", isPresented: $confirmingClear, titleVisibility: .visible
    ) {
      Button("Clear \(list.items.count) items", role: .destructive) {
        withAnimation(motion) {
          edits.perform(String(localized: "Cleared your list", comment: "Undo toast")) {
            list.clear()
          }
        }
      }
    }
    .sensoryFeedback(.selection, trigger: list.basket)
    .sensoryFeedback(.success, trigger: list.items.count) { old, new in new < old && old > 0 }
  }

  private var motion: Animation {
    Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
  }

  /// Share and more, in the bar beside the back button and the title.
  @ToolbarContentBuilder private var toolbar: some ToolbarContent {
    if !list.toBuy.isEmpty {
      ToolbarItem(placement: .primaryAction) {
        ShareLink(item: shareText, subject: Text("Shopping list")) {
          Label("Share list", systemImage: "square.and.arrow.up")
        }
        .accessibilityIdentifier("shopping.share")
      }
    }
    if !list.isEmpty {
      ToolbarItem(placement: .primaryAction) {
        Menu("More", systemImage: "ellipsis") {
          if !list.basket.isEmpty {
            Button("Untick all", systemImage: "circle") {
              withAnimation(motion) {
                edits.perform(String(localized: "Unticked everything", comment: "Undo toast")) {
                  list.untickAll()
                }
              }
            }
          }
          Button("Clear list", systemImage: "trash", role: .destructive) {
            confirmingClear = true
          }
        }
        .accessibilityIdentifier("shopping.more")
      }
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
        ? String(
          localized: "For \(bar).", comment: "Shopping list summary: the bar it's for, nothing new")
        : list.items.count == 1
          ? String(
            localized: "It lets you make \(newDrinks) more drinks at \(bar).",
            comment: "Shopping list summary, one item: how many drinks it unlocks, then the bar")
          : String(
            localized: "Everything here lets you make \(newDrinks) more drinks at \(bar).",
            comment: "Shopping list summary: how many drinks the list unlocks, then the bar")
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
      // The page zooms out of the bottle, as from Ingredients' rows.
      IngredientCatalogThumbnail(
        item: IngredientArtworkIndex.shared.items[key]
      )
      .opacity(inBasket ? 0.5 : 1)
      .matchedTransitionSource(id: item?.id ?? key.rawValue, in: cardNamespace)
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
      .accessibilityValue(
        inBasket
          ? String(localized: "Ticked", comment: "VoiceOver value: in the shopping basket")
          : String(localized: "Not ticked", comment: "VoiceOver value: not in the basket yet")
      )
      .accessibilityAddTraits(.isToggle)
      .accessibilityIdentifier("shopping.tick.\(key.rawValue)")
    }
    .padding(.leading, Theme.Space.xs)
    .pageListRow()
    .listRowInsets(.vertical, Theme.Space.xs)
    .swipeActions(edge: .leading) {
      Button(
        inBasket
          ? String(localized: "Untick", comment: "Swipe action: take out of the basket")
          : String(localized: "Got it", comment: "Swipe action: tick into the basket"),
        systemImage: inBasket ? "circle" : "checkmark"
      ) {
        withAnimation(motion) { list.toggleBasket(key) }
      }
      .tint(.accent)
    }
    .swipeActions(edge: .trailing) {
      Button("Remove", systemImage: "cart.badge.minus", role: .destructive) {
        withAnimation(motion) {
          edits.perform(
            String(localized: "Removed \(name) from your list", comment: "Undo toast")
          ) {
            list.remove(key)
          }
        }
      }
    }
    .contextMenu {
      Button("Add to \(model.bars.current.title) now", systemImage: "plus.circle") {
        withAnimation(motion) {
          edits.perform(
            String(
              localized: "Added \(name) to \(model.bars.current.title)",
              comment: "Undo toast: an ingredient, then a bar")
          ) {
            model.bar.insert(key)
            list.remove(key)
          }
        }
      }
      Button("Remove from list", systemImage: "cart.badge.minus", role: .destructive) {
        withAnimation(motion) {
          edits.perform(
            String(localized: "Removed \(name) from your list", comment: "Undo toast")
          ) {
            list.remove(key)
          }
        }
      }
    }
  }

  /// "For Negroni, Americano and 3 more" (the drinks it alone makes possible at the current
  /// bar), else "No substitute needed in Spritz", else "Gets 4 drinks closer", else "In 6 drinks".
  private func reason(for key: IngredientKey) -> String? {
    let improvements = model.improvements(adding: [key])
    let names = Self.newlyMakeable(improvements).map { $0.after.recipe.shownName() }
    if !names.isEmpty {
      return String(
        localized: "For \(Self.shortList(names))",
        comment: "Shopping list row: the drinks a bottle makes possible")
    }
    let upgraded = improvements.filter { $0.after.canMake && !$0.before.canMake }
    if !upgraded.isEmpty {
      return String(
        localized:
          "No substitute needed in \(Self.shortList(upgraded.map { $0.after.recipe.shownName() }))",
        comment: "Shopping list row: drinks that no longer need a stand-in")
    }
    if !improvements.isEmpty {
      return String(
        localized: "Gets \(improvements.count) drinks closer",
        comment: "Shopping list row: how many drinks need one bottle fewer")
    }
    guard let item = model.item(for: key), let catalog = CatalogData.bundled else { return nil }
    let uses = CatalogData.recipes(using: item, catalog: catalog, recipes: model.recipes).count
    return uses == 0
      ? nil
      : String(
        localized: "In \(uses) drinks", comment: "Shopping list row: how many drinks use it")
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
        SectionHeader(
          String(localized: "Buy next", comment: "Shopping list section: bottles worth adding")
        )
        .pageListSectionHeader()
      }
    }
  }

  /// A bottle worth adding: a tap opens its page (zooming from the bottle, as the list's rows
  /// do), the cart puts it on the list. Never on the list already, so the zoom ids don't clash.
  private func suggestion(_ requirement: BarRequirement, count: Int) -> some View {
    let key = requirement.purchaseKey
    let name = model.name(key)
    let item = model.item(for: key)
    let label = HStack(spacing: Theme.Space.m) {
      IngredientCatalogThumbnail(
        item: IngredientArtworkIndex.shared.items[key]
      )
      .matchedTransitionSource(id: item?.id ?? key.rawValue, in: cardNamespace)
      VStack(alignment: .leading, spacing: Theme.Space.xxs) {
        Text(name).textStyle(.ingredient).foregroundStyle(.textPrimary)
        Text(
          "Unlocks \(count) drinks",
          comment: "Under an ingredient: how many drinks buying it makes possible"
        )
        .textStyle(.meta)
        .foregroundStyle(.textSecondary)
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
          .accessibilityIdentifier("shopping.suggestion.\(key.rawValue)")
      } else {
        label.accessibilityElement(children: .combine)
      }
      Button {
        withAnimation(motion) {
          edits.perform(String(localized: "Added \(name) to your list", comment: "Undo toast")) {
            list.add(key)
          }
        }
      } label: {
        Image(systemName: "cart.badge.plus")
          .font(.body.weight(.semibold))
          .foregroundStyle(Color.textSecondary)
          .padding(.trailing, Theme.Space.xs)
          .frame(width: Theme.Size.iconButton + Theme.Space.l, alignment: .trailing)
          .frame(maxHeight: .infinity)
          .contentShape(.rect)
      }
      // A styled button in a list row takes only its own taps; the rest of the row is the link.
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
          let bar = model.bars.current.title
          let title =
            ticked.count == 1
            ? String(
              localized: "Added \(model.name(ticked[0])) to \(bar)",
              comment: "Undo toast: an ingredient, then a bar")
            : String(
              localized: "Added \(ticked.count) bottles to \(bar)",
              comment: "Undo toast: how many bottles, then a bar")
          edits.perform(title) {
            model.bar.formUnion(list.checkOut())
          }
        }
      } label: {
        Label(
          ticked.count == 1
            ? String(
              localized: "Add \(model.name(ticked[0])) to \(model.bars.current.title)",
              comment: "Shopping list button: a ticked ingredient goes into a bar")
            : String(
              localized: "Add \(ticked.count) bottles to \(model.bars.current.title)",
              comment: "Shopping list button: how many ticked bottles go into a bar"),
          systemImage: "checkmark")
      }
      .buttonStyle(.primaryAction)
      .readableWidth()
      .padding(.horizontal, Theme.Space.gutter)
      .padding(.bottom, Theme.Space.s)
      .accessibilityIdentifier("shopping.checkout")
      .transition(.move(edge: .bottom).combined(with: .opacity))
    }
  }

  // MARK: Text

  private var shareText: String {
    list.text(name: model.name) { key in
      model.item(for: key).flatMap {
        $0.commonBrands.first.map {
          String(localized: "e.g. \($0)", comment: "A usual brand to look for")
        }
      }
    }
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
    case 2:
      String(localized: "\(names[0]) and \(names[1])", comment: "Two drink names")
    case 3:
      String(localized: "\(names[0]), \(names[1]) and \(names[2])", comment: "Three drink names")
    default:
      String(
        localized: "\(names[0]), \(names[1]) and \(names.count - 2) more",
        comment: "Two drink names, then how many others")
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
    return brands.isEmpty
      ? nil
      : String(
        localized: "e.g. \(brands.joined(separator: ", "))",
        comment: "A usual brand to look for")
  }
}

/// The shopping list as a navigation value, for the stack that pushes it.
struct ShoppingListPage: Hashable {}
