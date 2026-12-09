import RecipeKit
import SwiftUI

/// The ingredients in the user's bar, grouped on shelves.
struct IngredientsView: View {
  @Bindable var model: MyBarModel
  let recipes: [Recipe]
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isManagingBars = false
  @State private var isScanning = false

  var body: some View {
    NavigationStack {
      ScrollView {
        LazyVStack(alignment: .leading, spacing: Theme.Space.s) {
          header
          HStack {
            BarSwitcher(bars: model.bars)
            Spacer(minLength: Theme.Space.s)
            NavigationLink(value: Destination.catalog) {
              Label("Catalog", systemImage: "square.grid.2x2")
                .textStyle(.label)
                .frame(minHeight: Theme.Size.iconButton)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.accent)
          }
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
      .navigationDestination(for: Destination.self) { _ in
        CatalogBrowseContent(catalog: CatalogData.bundled, category: nil, recipes: recipes)
          .toolbar(.visible, for: .navigationBar)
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

  private enum Destination: Hashable { case catalog }

  private var header: some View {
    HStack(alignment: .top) {
      VStack(alignment: .leading, spacing: Theme.Space.xs) {
        Text("Ingredients")
          .textStyle(.display)
          .accessibilityAddTraits(.isHeader)
        Text(summary)
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          .contentTransition(.numericText())
      }
      Spacer(minLength: Theme.Space.s)
      GlassIconButton("Scan bottles", systemImage: "camera.viewfinder") { isScanning = true }
        .accessibilityIdentifier("bar.scan")
      GlassIconButton("Manage bars", systemImage: "square.stack") { isManagingBars = true }
        .accessibilityIdentifier("bars.manage")
    }
    .padding(.horizontal, Theme.Space.xs)
    .padding(.bottom, Theme.Space.m)
  }

  private var summary: String {
    let ingredients = model.bar.count
    guard ingredients > 0 else { return "Nothing in \(model.bars.current.name) yet" }
    let drinks = model.results.canMake.count
    return
      "\(ingredients) \(ingredients == 1 ? "ingredient" : "ingredients") · makes \(drinks) \(drinks == 1 ? "drink" : "drinks")"
  }

  private var motion: Animation {
    Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
  }

  @ViewBuilder private var picker: some View {
    let shelves = model.visibleShelves
    let showsAll = model.search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    if showsAll {
      shelf("Most used", eyebrow: "Quick picks", keys: model.mostUsed)
    }
    ForEach(shelves) { shelf in
      let selected = shelf.keys.filter(model.contains).count
      self.shelf(
        shelf.group.title, eyebrow: selected > 0 ? "\(selected) in your bar" : nil,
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
      shelfHeader("Add to unlock", eyebrow: "One ingredient away")
    }
  }

  private func shelf(_ title: String, eyebrow: String?, keys: [IngredientKey]) -> some View {
    Section {
      ForEach(keys, id: \.self) { key in
        row(key, title: model.name(key), isOwned: model.contains(key)) { model.toggle(key) }
          .accessibilityIdentifier("ingredients.item.\(key.rawValue)")
      }
    } header: {
      shelfHeader(title, eyebrow: eyebrow)
    }
  }

  private func shelfHeader(_ title: String, eyebrow: String?) -> some View {
    SectionHeader(title, eyebrow: eyebrow)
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
        IngredientCatalogThumbnail(item: IngredientArtworkIndex.bundled.items[key])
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
