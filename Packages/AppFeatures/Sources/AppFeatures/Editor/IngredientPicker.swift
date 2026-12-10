import CatalogKit
import RecipeKit
import SwiftUI

/// Picks an ingredient name for the editor: My Bar's ingredient shelves (every ingredient the
/// library uses), searchable, plus "Use “…”" for any name that isn't on them. While searching,
/// matching lines from the library's recipes ("Fresh lime juice") come after the shelves.
struct IngredientPicker: View {
  let recipes: [Recipe]
  let onPick: (String) -> Void
  private let focusesSearch: Bool
  @State private var search: String
  @Environment(\.dismiss) private var dismiss
  @FocusState private var searchFocused: Bool

  init(
    initialText: String = "", recipes: [Recipe], focusesSearch: Bool = true,
    onPick: @escaping (String) -> Void
  ) {
    self.recipes = recipes
    self.onPick = onPick
    self.focusesSearch = focusesSearch
    _search = State(initialValue: initialText)
  }

  var body: some View {
    let shelves = Self.shelves(recipes: recipes, search: search)
    let typed = search.trimmingCharacters(in: .whitespacesAndNewlines)
    let lines = Self.recipeLines(recipes: recipes, search: search, excluding: shelves)
    let exact = (shelves.flatMap(\.names) + lines).contains {
      BrowseItem.fold($0) == BrowseItem.fold(typed)
    }
    NavigationStack {
      List {
        Section {
          HStack(spacing: Theme.Space.s) {
            Image(systemName: "magnifyingglass").foregroundStyle(.textTertiary)
            TextField("Search or type any ingredient", text: $search)
              .focused($searchFocused)
              .autocorrectionDisabled()
              .submitLabel(.done)
              .onSubmit { if !typed.isEmpty { choose(typed) } }
              .accessibilityIdentifier("picker.search")
          }
        }
        if !typed.isEmpty && !exact {
          Button {
            choose(typed)
          } label: {
            Label("Use “\(typed)”", systemImage: "plus")
          }
          .accessibilityIdentifier("picker.use-typed")
        }
        ForEach(shelves, id: \.title) { shelf in
          Section(shelf.title) {
            ForEach(shelf.names, id: \.self) { name in
              ingredientRow(name)
            }
          }
        }
        if !lines.isEmpty {
          Section("In recipes") {
            ForEach(lines, id: \.self) { name in
              ingredientRow(name)
            }
          }
        }
      }
      .scrollContentBackground(.hidden)
      .background(Color.dsBackground)
      .onAppear { searchFocused = focusesSearch }
      .navigationTitle("Ingredient")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
      }
    }
    .lowLightTheme()
  }

  private func ingredientRow(_ name: String) -> some View {
    Button {
      choose(name)
    } label: {
      HStack(spacing: Theme.Space.s) {
        IngredientCatalogThumbnail(
          item: IngredientArtworkIndex.forStyle(Appearance.shared.current).item(named: name))
        Text(name)
      }
      .foregroundStyle(.textPrimary)
    }
  }

  private func choose(_ name: String) {
    onPick(name)
    dismiss()
  }

  struct Shelf {
    let title: String
    let names: [String]
  }

  /// Ingredient names as recipes write them, matching every search word, up to 30. Empty when
  /// not searching (the shelves are the list then).
  static func recipeLines(recipes: [Recipe], search: String, excluding shelves: [Shelf] = [])
    -> [String]
  {
    let words = BrowseItem.fold(search).split(whereSeparator: \.isWhitespace)
    guard !words.isEmpty else { return [] }
    var seen = Set(shelves.flatMap(\.names).map(BrowseItem.fold))
    var names: [String] = []
    for ingredient in recipes.flatMap(\.ingredients) {
      let folded = BrowseItem.fold(ingredient.name)
      guard words.allSatisfy(folded.contains), seen.insert(folded).inserted else { continue }
      names.append(ingredient.name)
    }
    return Array(
      names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.prefix(30))
  }

  /// My Bar's shelves as names, narrowed to names containing every search word.
  static func shelves(
    recipes: [Recipe], search: String,
    catalog: any IngredientCatalog = BundledIngredientCatalog.shared
  ) -> [Shelf] {
    let words = BrowseItem.fold(search).split(whereSeparator: \.isWhitespace)
    let grouped = Dictionary(grouping: catalog.keys(in: recipes), by: catalog.group(of:))
    return IngredientGroup.allCases.compactMap { group in
      let names = (grouped[group] ?? []).map(catalog.displayName(of:))
        .filter { name in words.allSatisfy(BrowseItem.fold(name).contains) }
        .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
      return names.isEmpty ? nil : Shelf(title: group.title, names: names)
    }
  }
}
