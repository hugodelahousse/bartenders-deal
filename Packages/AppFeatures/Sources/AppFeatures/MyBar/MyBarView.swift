import RecipeKit
import SwiftUI

/// My Bar: tick what you have at home, see what you can make and what's one bottle away.
///
/// Two panes under one title: Drinks (can make / missing one / missing two, as Browse's card grid)
/// and Ingredients (every ingredient the recipes use, as chips on shelves, with search).
struct MyBarView: View {
  @State private var model: MyBarModel
  @State private var path: NavigationPath
  @State private var isManagingBars: Bool
  @State private var isScanning = false

  /// - Parameter isManagingBars: start with the bars manager open (routes).
  init(model: MyBarModel, path: [Recipe] = [], isManagingBars: Bool = false) {
    _model = State(initialValue: model)
    _path = State(initialValue: NavigationPath(path))
    _isManagingBars = State(initialValue: isManagingBars)
  }

  var body: some View {
    NavigationStack(path: $path) {
      MyBarContent(model: model, scan: { isScanning = true }) { isManagingBars = true }
        .toolbar(.hidden, for: .navigationBar)
        .catalogRecipeDestinations(recipes: model.recipes)
    }
    .environment(\.bars, model.bars)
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
}

private struct MyBarContent: View {
  @Bindable var model: MyBarModel
  let scan: () -> Void
  let manageBars: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.xl) {
        header
        switch model.pane {
        case .drinks: DrinksPane(model: model, motion: motion)
        case .ingredients: IngredientsPane(model: model, motion: motion)
        }
      }
      .padding(.top, Theme.Space.s)
      .padding(.bottom, Theme.Space.section)
    }
    .scrollDismissesKeyboard(.immediately)
    .background(Color.dsBackground)
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: Theme.Space.l) {
      VStack(alignment: .leading, spacing: Theme.Space.xs) {
        HStack(alignment: .center) {
          Text("My Bar")
            .textStyle(.display)
            .accessibilityAddTraits(.isHeader)
          Spacer(minLength: Theme.Space.m)
          GlassIconButton("Scan bottles", systemImage: "camera.viewfinder", action: scan)
            .accessibilityIdentifier("bar.scan")
          GlassIconButton("Manage bars", systemImage: "square.stack", action: manageBars)
            .accessibilityIdentifier("bars.manage")
        }
        Text(summary)
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          .contentTransition(.numericText())
      }
      .padding(.horizontal, Theme.Space.xs)
      .padding(.horizontal, Theme.Space.gutter)
      BarSwitcher(bars: model.bars)
      SegmentedToggle(
        [(MyBarModel.Pane.drinks, "Drinks"), (.ingredients, "Ingredients")],
        selection: $model.pane
      )
      .padding(.horizontal, Theme.Space.gutter)
    }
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
}

// MARK: - Drinks

private struct DrinksPane: View {
  @Bindable var model: MyBarModel
  let motion: Animation
  @Namespace private var cardNamespace

  private let columns = Array(
    repeating: GridItem(.flexible(), spacing: Theme.Space.cardGap, alignment: .top), count: 2)

  var body: some View {
    let results = model.results
    if model.bar.isEmpty {
      EmptyState(
        "Your bar is empty", systemImage: "wineglass",
        message: "Tick the bottles, fruit and mixers you have at home to see what you can make.",
        actionTitle: "Stock your bar"
      ) {
        withAnimation(motion) { model.pane = .ingredients }
      }
      .padding(.top, Theme.Space.xxxl)
    } else {
      VStack(alignment: .leading, spacing: Theme.Space.section) {
        if !results.unlocks.isEmpty { buyNext(results) }
        section(
          "You can make", count: results.canMake.count,
          empty: "Nothing yet. The drinks below are one or two bottles away."
        ) {
          ForEach(results.canMake) { match in
            card(match, meta: match.missingExtras.first.map { "No \($0.line.lowercased())" })
          }
        }
        if !results.missingOne.isEmpty {
          section("Missing one ingredient", count: results.missingOne.count) {
            ForEach(results.missingOne) { match in
              card(match, meta: "Missing: \(match.missing[0].name)", add: match.missing[0])
            }
          }
        }
        if !results.missingTwo.isEmpty {
          section("Missing two", count: results.missingTwo.count) {
            ForEach(results.missingTwo) { match in
              card(match, meta: "Missing: \(match.missing.map(\.name).joined(separator: ", "))")
            }
          }
        }
      }
    }
  }

  /// The ingredients that would unlock the most "missing one" drinks, as one-tap chips.
  private func buyNext(_ results: BarResults) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      SectionHeader("Add to unlock", eyebrow: "One bottle away")
        .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
      ChipRow {
        ForEach(results.unlocks.prefix(8), id: \.requirement) { unlock in
          TagChip("\(unlock.requirement.name) · \(unlock.count)", systemImage: "plus") {
            withAnimation(motion) { model.add(unlock.requirement) }
          }
          .accessibilityLabel("Add \(unlock.requirement.name)")
          .accessibilityHint(
            "Unlocks \(unlock.count) \(unlock.count == 1 ? "drink" : "drinks")")
        }
      }
    }
  }

  private func section<Cards: View>(
    _ title: String, count: Int, empty: String? = nil, @ViewBuilder cards: () -> Cards
  ) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      SectionHeader(title, eyebrow: "\(count) \(count == 1 ? "drink" : "drinks")")
        .padding(.horizontal, Theme.Space.xs)
      if count == 0, let empty {
        Text(empty)
          .textStyle(.body)
          .foregroundStyle(.textSecondary)
          .padding(.horizontal, Theme.Space.xs)
      } else {
        LazyVGrid(columns: columns, spacing: Theme.Space.cardGap) { cards() }
      }
    }
    .padding(.horizontal, Theme.Space.gutter)
  }

  private func card(_ match: BarMatch, meta: String?, add: BarRequirement? = nil) -> some View {
    CardNavigationLink(value: match.recipe, namespace: cardNamespace) {
      RecipeCard(
        match.recipe.name, artwork: .cocktail(match.recipe),
        eyebrow: RecipeFormatting.participle(match.recipe.technique), meta: meta)
    }
    .buttonStyle(.plain)
    .overlay(alignment: .topTrailing) {
      if let add {
        GlassIconButton("Add \(add.name) to your bar", systemImage: "plus", size: 36) {
          withAnimation(motion) { model.add(add) }
        }
        .padding(Theme.Space.s)
      }
    }
  }
}

// MARK: - Ingredients

private struct IngredientsPane: View {
  @Bindable var model: MyBarModel
  let motion: Animation

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.Space.xxl) {
      SearchField(text: $model.search, prompt: "Search ingredients")
        .padding(.horizontal, Theme.Space.gutter)
      let shelves = model.visibleShelves
      if model.search.trimmingCharacters(in: .whitespaces).isEmpty {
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
      if !model.bar.isEmpty {
        Button("Empty the bar") {
          withAnimation(motion) { model.bar = [] }
        }
        .buttonStyle(.textAction)
        .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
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
              withAnimation(Theme.Motion.snappy) { model.toggle(key) }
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
