import RecipeKit
import SwiftUI

/// The ingredients in the user's bar, grouped on shelves.
struct IngredientsView: View {
  @Bindable var model: MyBarModel
  let recipes: [Recipe]
  @State private var isScanning = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: Theme.Space.xl) {
          header
          picker
        }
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
      NavigationLink(value: Destination.catalog) {
        Label("Catalog", systemImage: "square.grid.2x2")
          .textStyle(.label)
          .frame(minHeight: Theme.Size.iconButton)
      }
      .buttonStyle(.plain)
      .foregroundStyle(.accent)
    }
    .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
  }

  private var summary: String {
    let ingredients = model.bar.count
    guard ingredients > 0 else { return "Nothing in your bar yet" }
    let drinks = model.results.canMake.count
    return
      "\(ingredients) \(ingredients == 1 ? "ingredient" : "ingredients") · makes \(drinks) \(drinks == 1 ? "drink" : "drinks")"
  }

  private var motion: Animation {
    Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
  }

  private var picker: some View {
    VStack(alignment: .leading, spacing: Theme.Space.xxl) {
      SearchField(text: $model.search, prompt: "Search ingredients")
        .padding(.horizontal, Theme.Space.gutter)
      let shelves = model.visibleShelves
      if model.search.trimmingCharacters(in: .whitespaces).isEmpty {
        shelf("Most used", eyebrow: "Quick picks", keys: model.mostUsed)
        let unlocks = model.results.unlocks
        if !unlocks.isEmpty { buyNext(unlocks) }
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
      if !model.bar.isEmpty {
        Button("Empty the bar") {
          withAnimation(motion) { model.bar = [] }
        }
        .buttonStyle(.textAction)
        .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
      }
    }
  }

  private func buyNext(_ unlocks: [(requirement: BarRequirement, count: Int)]) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      SectionHeader("Add to unlock", eyebrow: "One ingredient away")
        .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
      ChipRow {
        ForEach(unlocks.prefix(8), id: \.requirement) { unlock in
          TagChip("\(unlock.requirement.name) · \(unlock.count)", systemImage: "plus") {
            withAnimation(motion) { model.add(unlock.requirement) }
          }
          .accessibilityLabel("Add \(unlock.requirement.name)")
          .accessibilityHint("Unlocks \(unlock.count) \(unlock.count == 1 ? "drink" : "drinks")")
        }
      }
    }
  }

  private func shelf(_ title: String, eyebrow: String?, keys: [IngredientKey]) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      SectionHeader(title, eyebrow: eyebrow)
        .padding(.horizontal, Theme.Space.xs)
      GlassEffectContainer(spacing: Theme.Space.s) {
        FlowLayout(spacing: Theme.Space.s) {
          ForEach(keys, id: \.self) { key in
            let isOn = model.contains(key)
            TagChip(model.name(key), systemImage: isOn ? "checkmark" : nil, isSelected: isOn) {
              withAnimation(motion) { model.toggle(key) }
            }
          }
        }
      }
    }
    .padding(.horizontal, Theme.Space.gutter)
  }
}

/// Lays children out left to right, wrapping to a new line when the next one doesn't fit.
private struct FlowLayout: Layout {
  var spacing: CGFloat

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let rows = rows(width: proposal.width ?? .infinity, subviews: subviews)
    let width = rows.map(\.width).max() ?? 0
    let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
    return CGSize(width: proposal.width ?? width, height: height)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    var y = bounds.minY
    for row in rows(width: bounds.width, subviews: subviews) {
      var x = bounds.minX
      for index in row.indices {
        let size = subviews[index].sizeThatFits(.unspecified)
        subviews[index].place(
          at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: .init(size))
        x += size.width + spacing
      }
      y += row.height + spacing
    }
  }

  private struct Row {
    var indices: [Int] = []
    var width: CGFloat = 0
    var height: CGFloat = 0
  }

  private func rows(width: CGFloat, subviews: Subviews) -> [Row] {
    var rows: [Row] = []
    var row = Row()
    for index in subviews.indices {
      let size = subviews[index].sizeThatFits(.unspecified)
      let needed = row.indices.isEmpty ? size.width : row.width + spacing + size.width
      if needed > width, !row.indices.isEmpty {
        rows.append(row)
        row = Row()
      }
      row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
      row.height = max(row.height, size.height)
      row.indices.append(index)
    }
    if !row.indices.isEmpty { rows.append(row) }
    return rows
  }
}
