import CatalogKit
import RecipeKit
import SwiftUI

/// The ingredients in the user's bar, grouped on shelves.
struct IngredientsView: View {
  @Bindable var model: MyBarModel
  /// Opens at the foot of the page (the `ingredients/foot` route, for About Last Word).
  var startsAtEnd = false
  private static let aboutID = "ingredients.about"
  @Environment(ShoppingList.self) private var shoppingList: ShoppingList?
  @Environment(\.edits) private var edits
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isScanning = false
  @State private var showingAbout = false
  /// A row's bottle zooms into its page.
  @Namespace private var cardNamespace
  @State private var pane = DetailPane()
  @Environment(\.horizontalSizeClass) private var widthClass

  var body: some View {
    ListDetail(pane: pane) {
      ScrollViewReader { proxy in
        List {
          SearchField(text: $model.search, prompt: String(localized: "Search ingredients"))
            .pageListChrome()
          picker
        }
        .task {
          guard startsAtEnd else { return }
          try? await Task.sleep(for: .milliseconds(300))
          proxy.scrollTo(Self.aboutID, anchor: .bottom)
        }
      }
      .pageList()
      .scrollDismissesKeyboard(.immediately)
      .navigationTitle("Ingredients")
      .toolbarTitleDisplayMode(.inlineLarge)
      .toolbar { toolbar }
      .catalogRecipeDestinations(recipes: model.recipes)
      .navigationDestination(for: ShoppingListPage.self) { _ in
        if let shoppingList { ShoppingListView(model: model, list: shoppingList) }
      }
      .task(id: Appearance.shared.current) {
        let style = Appearance.shared.current
        CatalogArt.prefetch(
          IngredientArtworkIndex.shared.items.values,
          height: IngredientArtworkIndex.height, style: style)
      }
    } placeholder: {
      // The shelf and what's missing from it, side by side.
      if let shoppingList {
        ShoppingListView(model: model, list: shoppingList)
          .onAppear { pane.shown = AnyHashable(ShoppingListPage()) }
          .catalogRecipeDestinations(recipes: model.recipes)
      } else {
        Color.dsBackground.ignoresSafeArea()
      }
    }
    .sheet(isPresented: $showingAbout) { AboutView() }
    .sheet(isPresented: $isScanning) {
      if let matcher = BarScanMatcher.bundled {
        BarScanView(model: BarScanModel(bars: model.bars, matcher: matcher))
          .lowLightTheme()
      }
    }
  }

  /// "Ingredients" and the scanner in the navigation bar, as on Recipes, so both tabs start at
  /// the same height.
  @ToolbarContentBuilder private var toolbar: some ToolbarContent {
    // The bar line and the scanner in the title's area: below it, the system leaves room we
    // can't use, and a bar button would sit on a row of its own above the title.
    ToolbarItem(placement: .largeTitle) {
      VStack(alignment: .leading, spacing: Theme.Space.xs) {
        HStack {
          Text("Ingredients")
            .textStyle(.display)
            .accessibilityAddTraits(.isHeader)
          Spacer(minLength: Theme.Space.s)
          if !putsScanInBar {
            GlassIconButton(String(localized: "Scan bottles"), systemImage: "camera.viewfinder") {
              isScanning = true
            }
            .accessibilityIdentifier("bar.scan")
          }
        }
        BarLine(model: model)
      }
      .padding(.leading, Theme.Space.xs + pane.titleLeading)
      .padding(.trailing, pane.titleInset)
      .offset(y: pane.titleDrop)
    }
    if putsScanInBar {
      ToolbarItem(placement: .topBarTrailing) {
        Button("Scan bottles", systemImage: "camera.viewfinder") { isScanning = true }
          .tint(.textPrimary)
          .accessibilityIdentifier("bar.scan")
      }
    }
  }

  /// As on Recipes: clear of the status icons on a wide page with no list column.
  private var putsScanInBar: Bool { widthClass == .regular && !pane.isSplit }

  private var motion: Animation {
    Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
  }

  @ViewBuilder private var picker: some View {
    let shelves = model.visibleShelves(style: Appearance.shared.current)
    let showsAll = model.search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    if showsAll {
      if let shoppingList, !shoppingList.items.isEmpty { shopping(shoppingList) }
      shelf(
        String(localized: "Most used", comment: "Ingredients shelf: the most needed ones"),
        detail: nil, keys: model.mostUsed)
    }
    ForEach(shelves) { shelf in
      let selected = shelf.keys.filter(model.contains).count
      self.shelf(
        shelf.group.title,
        detail: selected > 0
          ? String(
            localized: "\(selected) in your bar",
            comment: "Shelf header detail: how many of its ingredients the bar holds")
          : nil,
        keys: shelf.keys)
    }
    if shelves.isEmpty {
      EmptyState(
        String(localized: "Not on the shelf", comment: "Ingredients search found nothing"),
        message: String(localized: "No ingredient matches “\(model.search)”.")
      )
      .pageListChrome()
    }
    if showsAll {
      let unlocks = model.results.unlocks
      if !unlocks.isEmpty { buyNext(unlocks) }
      if !model.bar.isEmpty {
        Button("Empty the bar") {
          withAnimation(motion) {
            edits.perform(
              String(localized: "Emptied \(model.bars.current.title)", comment: "Undo toast")
            ) { model.bar = [] }
          }
        }
        .buttonStyle(.textAction)
        .padding(Theme.Space.xs)
        .pageListChrome()
      }
      // The app's version, policies and credits (#183): at the foot of the page, out of every
      // journey's way (no settings in the headers).
      // A quiet footer line, not a second action: "Empty the bar" is the page's last action.
      Button {
        showingAbout = true
      } label: {
        Text("About Last Word")
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          .frame(maxWidth: .infinity, minHeight: Theme.Space.xxl)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .padding(.top, Theme.Space.l)
      .pageListChrome()
      .accessibilityIdentifier("ingredients.about")
      .id(Self.aboutID)
    }
  }

  /// The shopping list, folded into one row at the top: what's on it, a tap pushes it (ticking,
  /// "Add to bar" and the rest live there).
  private func shopping(_ list: ShoppingList) -> some View {
    let names = list.toBuy.map { model.shelfName($0, style: Appearance.shared.current) }
    let ticked = list.basket.count
    return Section {
      ShoppingListLink {
        HStack(spacing: Theme.Space.m) {
          VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            Text(
              names.isEmpty
                ? String(
                  localized: "All in the basket",
                  comment: "Shopping list row: everything on the list is ticked")
                : ShoppingListView.shortList(names)
            )
            .textStyle(.ingredient)
            .foregroundStyle(.textPrimary)
            .lineLimit(2)
            if ticked > 0 {
              Text("\(ticked) in the basket, ready to add to \(model.bars.current.title)")
                .textStyle(.meta)
                .foregroundStyle(.textSecondary)
            }
          }
          .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
          Spacer(minLength: Theme.Space.xs)
          Image(systemName: "chevron.right")
            .imageScale(.small)
            .foregroundStyle(.textTertiary)
            .padding(.trailing, Theme.Space.s)
        }
        .padding(.vertical, Theme.Space.s)
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityHint("Opens the shopping list")
      .accessibilityIdentifier("ingredients.shopping")
      .padding(.leading, Theme.Space.xs)
      .pageListRow(isSelected: pane.isSplit && pane.shown == AnyHashable(ShoppingListPage()))
    } header: {
      shelfHeader(String(localized: "Shopping list"), detail: "\(list.items.count)")
    }
  }

  private func buyNext(_ unlocks: [(requirement: BarRequirement, count: Int)]) -> some View {
    Section {
      ForEach(unlocks.prefix(8), id: \.requirement) { unlock in
        let title =
          unlock.requirement.keys.count == 1
          ? model.shelfName(unlock.requirement.purchaseKey, style: Appearance.shared.current)
          : unlock.requirement.name
        row(
          unlock.requirement.keys[0], title: title,
          subtitle: String(
            localized: "Unlocks \(unlock.count) drinks",
            comment: "Under an ingredient: how many drinks buying it makes possible"),
          toggle: String(localized: "Add \(title) to bar", comment: "VoiceOver: button on a row")
        ) {
          edits.perform(
            String(
              localized: "Added \(title) to \(model.bars.current.title)",
              comment: "Undo toast: an ingredient, then a bar")
          ) {
            model.add(unlock.requirement)
          }
        }
      }
    } header: {
      shelfHeader(
        String(
          localized: "One ingredient away",
          comment: "Ingredients shelf: buys that each unlock a drink"),
        detail: nil)
    }
  }

  private func shelf(_ title: String, detail: String?, keys: [IngredientKey]) -> some View {
    Section {
      // Ids unique to the shelf: "Most used" repeats keys from the other shelves, and a list
      // with the same id twice draws one of them blank (a tap there opened the next row).
      ForEach(keys.map { ShelfRow(shelf: title, key: $0) }) { item in
        let name = model.shelfName(item.key, style: Appearance.shared.current)
        row(item.key, title: name, isOwned: model.contains(item.key)) {
          let bar = model.bars.current.title
          edits.perform(
            model.contains(item.key)
              ? String(
                localized: "Took \(name) out of \(bar)",
                comment: "Undo toast: an ingredient, then a bar")
              : String(
                localized: "Added \(name) to \(bar)",
                comment: "Undo toast: an ingredient, then a bar")
          ) {
            model.toggle(item.key)
          }
        }
      }
    } header: {
      shelfHeader(title, detail: detail)
    }
  }

  private func shelfHeader(_ title: String, detail: String?) -> some View {
    SectionHeader(title, detail: detail).pageListSectionHeader()
  }

  /// One ingredient: a tap opens its page, the mark on the right adds or removes it (or, for
  /// `toggle`'s rows, does that action: "Add Tequila to bar").
  private func row(
    _ key: IngredientKey, title: String, subtitle: String? = nil, isOwned: Bool = false,
    toggle: String? = nil, action: @escaping () -> Void
  ) -> some View {
    let item = model.item(for: key)
    let thumbnail = IngredientCatalogThumbnail(
      item: IngredientArtworkIndex.shared.items[key])
    let label = HStack(spacing: Theme.Space.m) {
      if let item {
        thumbnail.matchedTransitionSource(id: item.id, in: cardNamespace)
      } else {
        thumbnail
      }
      VStack(alignment: .leading, spacing: Theme.Space.xxs) {
        Text(title)
          .textStyle(.ingredient)
          .foregroundStyle(.textPrimary)
        if let subtitle {
          Text(subtitle).textStyle(.meta).foregroundStyle(.textSecondary)
        }
      }
      // The separator starts at the name, whatever the art draws.
      .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
      Spacer(minLength: Theme.Space.xs)
    }
    .contentShape(.rect)
    return HStack(spacing: 0) {
      if let item {
        CardNavigationLink(value: item, namespace: cardNamespace) { label }
          .accessibilityElement(children: .combine)
          .accessibilityHint("Opens its page")
          .accessibilityIdentifier("ingredients.item.\(key.rawValue)")
      } else {
        label.accessibilityElement(children: .combine)
      }
      Button {
        withAnimation(motion, action)
      } label: {
        // The whole right end of the row, not just the glyph.
        OwnedMark(isOwned: isOwned)
          .padding(.trailing, Theme.Space.xs)
          .frame(width: Theme.Size.iconButton + Theme.Space.l, alignment: .trailing)
          .frame(maxHeight: .infinity)
          .contentShape(.rect)
      }
      // A styled button in a list row takes only its own taps; the rest of the row is the link.
      .buttonStyle(.plain)
      .sensoryFeedback(.selection, trigger: isOwned)
      .accessibilityLabel(toggle ?? title)
      .accessibilityValue(
        toggle == nil
          ? (isOwned
            ? String(localized: "Owned", comment: "VoiceOver value: the ingredient is in the bar")
            : String(
              localized: "Not owned", comment: "VoiceOver value: the ingredient isn't in the bar"))
          : ""
      )
      .accessibilityAddTraits(toggle == nil ? .isToggle : [])
      .accessibilityIdentifier("ingredients.toggle.\(key.rawValue)")
    }
    .padding(.leading, Theme.Space.xs)
    .pageListRow(
      isSelected: pane.isSplit && item.map { pane.shown == AnyHashable($0.id) } ?? false
    )
    // The bottle art is tall: the system's row inset on top of it would fit a shelf less.
    .listRowInsets(.vertical, Theme.Space.xs)
  }
}

/// Opens the shopping list: pushed on a phone, back in its place beside the shelf with room for it.
private struct ShoppingListLink<Label: View>: View {
  @ViewBuilder let label: () -> Label
  @Environment(\.opensInPane) private var pane

  var body: some View {
    if let pane {
      Button(action: { pane.closePage() }, label: label)
    } else {
      NavigationLink(value: ShoppingListPage(), label: label)
        .navigationLinkIndicatorVisibility(.hidden)
    }
  }
}

/// Whether an ingredient is in the bar: a filled check when it is, a plus when it isn't. The same
/// mark on the bar's rows and on the ingredient's page.
struct OwnedMark: View {
  let isOwned: Bool

  var body: some View {
    Image(systemName: isOwned ? "checkmark.circle.fill" : "plus.circle")
      .font(.title3)
      .foregroundStyle(isOwned ? Color.accent : Color.textSecondary)
      .contentTransition(.symbolEffect(.replace))
      .accessibilityHidden(true)
  }
}

/// A row's identity on one shelf.
private struct ShelfRow: Identifiable, Hashable {
  let shelf: String
  let key: IngredientKey
  var id: Self { self }
}
