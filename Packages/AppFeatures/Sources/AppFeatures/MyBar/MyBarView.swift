import CatalogKit
import RecipeKit
import SwiftUI

/// The ingredients in the user's bar, grouped on shelves.
struct IngredientsView: View {
  @Bindable var model: MyBarModel
  @Environment(ShoppingList.self) private var shoppingList: ShoppingList?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isManagingBars = false
  @State private var isScanning = false

  var body: some View {
    NavigationStack {
      ScrollView {
        LazyVStack(alignment: .leading, spacing: Theme.Space.s) {
          header
          SearchField(text: $model.search, prompt: "Search ingredients")
          picker
        }
        .padding(.horizontal, Theme.Space.gutter)
        .padding(.top, Theme.Space.s)
        .padding(.bottom, Theme.Space.section)
      }
      .scrollDismissesKeyboard(.immediately)
      .background(Color.dsBackground)
      .toolbar(.hidden, for: .navigationBar)
      .task(id: Appearance.shared.current) {
        let style = Appearance.shared.current
        CatalogArt.prefetch(
          IngredientArtworkIndex.forStyle(style).items.values,
          height: IngredientArtworkIndex.height, style: style)
      }
    }
    .sheet(isPresented: $isManagingBars) {
      NavigationStack { BarsView(model: model) }
        .presentationDetents([.medium, .large])
        .lowLightTheme()
    }
    .sheet(isPresented: $isScanning) {
      if let matcher = BarScanMatcher.bundled {
        BarScanView(model: BarScanModel(bars: model.bars, matcher: matcher))
          .lowLightTheme()
      }
    }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: Theme.Space.xs) {
      HStack {
        Text("Ingredients")
          .textStyle(.display)
          .accessibilityAddTraits(.isHeader)
        Spacer(minLength: Theme.Space.s)
        GlassIconButton("Scan bottles", systemImage: "camera.viewfinder") { isScanning = true }
          .accessibilityIdentifier("bar.scan")
        BarMenu(bars: model.bars) { isManagingBars = true }
      }
      Text(summary)
        .textStyle(.meta)
        .foregroundStyle(.textSecondary)
        .contentTransition(.numericText())
    }
    .padding(.horizontal, Theme.Space.xs)
    .padding(.bottom, Theme.Space.m)
  }

  private var summary: String {
    let bar = model.bars.current.name
    let ingredients = model.bar.count
    guard ingredients > 0 else { return "Nothing in \(bar) yet" }
    let drinks = model.results.canMake.count
    return
      "\(bar) · \(ingredients) \(ingredients == 1 ? "ingredient" : "ingredients") · makes \(drinks) \(drinks == 1 ? "drink" : "drinks")"
  }

  private var motion: Animation {
    Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
  }

  @ViewBuilder private var picker: some View {
    let shelves = model.visibleShelves
    let showsAll = model.search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    if showsAll {
      if let shoppingList, !shoppingList.items.isEmpty { shopping(shoppingList) }
      shelf("Most used", detail: nil, keys: model.mostUsed)
    }
    ForEach(shelves) { shelf in
      let selected = shelf.keys.filter(model.contains).count
      self.shelf(
        shelf.group.title, detail: selected > 0 ? "\(selected) in your bar" : nil,
        keys: shelf.keys)
    }
    if shelves.isEmpty {
      EmptyState(
        "Not on the shelf", systemImage: "magnifyingglass",
        message: "No ingredient matches “\(model.search)”.")
    }
    if showsAll {
      let unlocks = model.results.unlocks
      if !unlocks.isEmpty { buyNext(unlocks) }
      if !model.bar.isEmpty {
        Button("Empty the bar") {
          withAnimation(motion) { model.bar = [] }
        }
        .buttonStyle(.textAction)
        .padding(Theme.Space.xs)
      }
    }
  }

  /// Bottles to buy, from Tonight and recipe pages. Tapping one means you've got it: it moves into
  /// the bar.
  private func shopping(_ list: ShoppingList) -> some View {
    Section {
      ForEach(list.items, id: \.self) { key in
        row(key, title: model.name(key), subtitle: "Tap when you've got it") {
          model.bar.insert(key)
          list.remove(key)
        }
        .contextMenu {
          Button("Remove from list", systemImage: "cart.badge.minus", role: .destructive) {
            withAnimation(motion) { list.remove(key) }
          }
        }
        .accessibilityIdentifier("ingredients.shopping.\(key.rawValue)")
      }
    } header: {
      shelfHeader("Shopping list", detail: "\(list.items.count)")
    }
  }

  private func buyNext(_ unlocks: [(requirement: BarRequirement, count: Int)]) -> some View {
    Section {
      ForEach(unlocks.prefix(8), id: \.requirement) { unlock in
        row(
          unlock.requirement.keys[0], title: unlock.requirement.name,
          subtitle: "Unlocks \(unlock.count) \(unlock.count == 1 ? "drink" : "drinks")"
        ) {
          model.add(unlock.requirement)
        }
      }
    } header: {
      shelfHeader("One ingredient away", detail: nil)
    }
  }

  private func shelf(_ title: String, detail: String?, keys: [IngredientKey]) -> some View {
    Section {
      ForEach(keys, id: \.self) { key in
        row(key, title: model.name(key), isOwned: model.contains(key)) { model.toggle(key) }
          .accessibilityIdentifier("ingredients.item.\(key.rawValue)")
      }
    } header: {
      shelfHeader(title, detail: detail)
    }
  }

  private func shelfHeader(_ title: String, detail: String?) -> some View {
    SectionHeader(title, detail: detail)
      .padding(.horizontal, Theme.Space.xs)
      .padding(.top, Theme.Space.m)
  }

  private func row(
    _ key: IngredientKey, title: String, subtitle: String? = nil, isOwned: Bool = false,
    action: @escaping () -> Void
  ) -> some View {
    Button {
      withAnimation(motion, action)
    } label: {
      HStack(spacing: Theme.Space.m) {
        IngredientCatalogThumbnail(
          item: IngredientArtworkIndex.forStyle(Appearance.shared.current).items[key])
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
          Text(title)
            .textStyle(.ingredient)
            .foregroundStyle(.textPrimary)
          if let subtitle {
            Text(subtitle).textStyle(.meta).foregroundStyle(.textSecondary)
          }
        }
        Spacer(minLength: Theme.Space.xs)
        Image(systemName: isOwned ? "checkmark.circle.fill" : "plus.circle")
          .font(.title3)
          .foregroundStyle(isOwned ? Color.accent : Color.textSecondary)
          .accessibilityHidden(true)
      }
      .padding(.horizontal, Theme.Space.xs)
      .padding(.bottom, Theme.Space.xs)
      .contentShape(.rect)
      .overlay(alignment: .bottom) {
        Rectangle().fill(Color.hairline).frame(height: 0.5)
      }
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isOwned ? .isSelected : [])
  }

}
