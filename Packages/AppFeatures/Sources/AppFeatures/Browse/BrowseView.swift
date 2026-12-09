import Observation
import RecipeKit
import SwiftData
import SwiftUI

/// State of the Browse screen. Search keys are folded once in `init`, and `results` is recomputed
/// only when the query changes, never per frame.
@MainActor
@Observable
final class BrowseModel {
  let items: [BrowseItem]
  let facetOptions: [BrowseFacet: [BrowseFilterValue]]
  var query: BrowseQuery {
    didSet { if query != oldValue { results = query.apply(to: items) } }
  }
  private(set) var results: [BrowseItem]

  init(recipes: [Recipe], query: BrowseQuery = .init()) {
    items = recipes.map(BrowseItem.init)
    facetOptions = Dictionary(
      uniqueKeysWithValues: BrowseFacet.allCases.map { ($0, $0.options(in: recipes)) })
    self.query = query
    results = query.apply(to: items)
  }
}

/// The library: every recipe as a two-column grid of cards, with search (name, ingredient) and
/// filter chips (spirit, IBA category, flavor, strength) pinned above it.
struct BrowseView: View {
  @State private var model: BrowseModel
  /// Value-based so a route can open Browse with a recipe already pushed.
  @State private var path: [Recipe]

  init(recipes: [Recipe], query: BrowseQuery = .init(), path: [Recipe] = []) {
    _model = State(initialValue: BrowseModel(recipes: recipes, query: query))
    _path = State(initialValue: path)
  }

  var body: some View {
    NavigationStack(path: $path) {
      BrowseContent(model: model)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
    }
  }
}

private struct BrowseContent: View {
  @Bindable var model: BrowseModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private let columns = Array(
    repeating: GridItem(.flexible(), spacing: Theme.Space.cardGap, alignment: .top), count: 2)

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        Text("Library")
          .textStyle(.display)
          .accessibilityAddTraits(.isHeader)
          .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
          .padding(.top, Theme.Space.s)
        LazyVGrid(columns: columns, spacing: Theme.Space.cardGap, pinnedViews: .sectionHeaders) {
          Section {
            ForEach(model.results) { item in
              NavigationLink(value: item.recipe) {
                RecipeCard(
                  item.recipe.name, artwork: item.artwork,
                  eyebrow: RecipeFormatting.participle(item.recipe.technique))
              }
              .buttonStyle(.plain)
            }
          } header: {
            controls
          }
        }
        .padding(.horizontal, Theme.Space.gutter)
        if model.results.isEmpty {
          EmptyState(
            "Nothing on the menu", systemImage: "wineglass",
            message: noResultsMessage,
            actionTitle: "Clear search and filters"
          ) {
            withAnimation(motion) { model.query = .init() }
          }
          .padding(.top, Theme.Space.section)
        }
      }
      .padding(.bottom, Theme.Space.section)
    }
    .scrollDismissesKeyboard(.immediately)
    .background(Color.dsBackground)
  }

  /// Search, filter chips and the result count; pinned while the cards scroll under it.
  private var controls: some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      SearchField(text: $model.query.text, prompt: "Search drinks or ingredients")
      ChipRow {
        ForEach(BrowseFacet.allCases) { facet in
          FacetChip(
            facet: facet, options: model.facetOptions[facet] ?? [], query: $model.query,
            animation: motion)
        }
      }
      .padding(.horizontal, -Theme.Space.gutter)
      HStack {
        Text(countText)
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          .contentTransition(.numericText(value: Double(model.results.count)))
        Spacer()
        if model.query.hasFilters {
          Button("Clear filters") {
            withAnimation(motion) { model.query.clearFilters() }
          }
          .buttonStyle(.textAction)
        }
      }
      .padding(.horizontal, Theme.Space.xs)
      .frame(minHeight: Theme.Space.xxl)
    }
    .padding(.top, Theme.Space.m)
    .padding(.bottom, Theme.Space.s)
    .pinnedBarBackground()
  }

  private var countText: String {
    let count = model.results.count
    let noun = count == 1 ? "drink" : "drinks"
    return model.query.isEmpty ? "\(count) \(noun)" : "\(count) of \(model.items.count) \(noun)"
  }

  private var noResultsMessage: String {
    let text = model.query.text.trimmingCharacters(in: .whitespaces)
    switch (text.isEmpty, model.query.hasFilters) {
    case (false, false): return "No drinks match “\(text)”. Try another spelling."
    case (false, true): return "No drinks match “\(text)” with these filters. Try fewer filters."
    default: return "No drinks match these filters. Try fewer filters."
    }
  }

  private var motion: Animation {
    Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
  }
}

/// A facet's `MenuChip`: titled with the selection ("Gin", "Gin +1"), its menu toggles values.
private struct FacetChip: View {
  let facet: BrowseFacet
  let options: [BrowseFilterValue]
  @Binding var query: BrowseQuery
  let animation: Animation

  var body: some View {
    let selected = query.selection(facet)
    MenuChip(title(selected), isSelected: !selected.isEmpty) {
      if !selected.isEmpty {
        Button("Any \(facet.title.lowercased())", systemImage: "xmark") {
          withAnimation(animation) { query.clear(facet) }
        }
        Divider()
      }
      ForEach(options, id: \.self) { value in
        Toggle(
          value.title,
          isOn: Binding(
            get: { query.contains(value) },
            set: { _ in withAnimation(animation) { query.toggle(value) } }
          ))
      }
    }
    .accessibilityLabel(facet.title)
    .accessibilityValue(selected.isEmpty ? "Any" : selected.map(\.title).joined(separator: ", "))
  }

  private func title(_ selected: [BrowseFilterValue]) -> String {
    switch selected.count {
    case 0: facet.title
    case 1: selected[0].title
    default: "\(selected[0].title) +\(selected.count - 1)"
    }
  }
}

/// Normal launch: Browse over the live library.
struct LibraryHomeView: View {
  let library: RecipeLibrary

  var body: some View {
    BrowseView(recipes: library.recipes)
      .modelContainer(library.container)
  }
}
