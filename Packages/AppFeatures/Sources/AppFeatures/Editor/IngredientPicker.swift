import RecipeKit
import SwiftUI

/// Picks an ingredient name for the editor: My Bar's ingredient shelves (every ingredient the
/// library uses), searchable, plus "Use “…”" for any name that isn't on them.
struct IngredientPicker: View {
  let recipes: [Recipe]
  let onPick: (String) -> Void
  @State private var search: String
  @Environment(\.dismiss) private var dismiss

  init(initialText: String = "", recipes: [Recipe], onPick: @escaping (String) -> Void) {
    self.recipes = recipes
    self.onPick = onPick
    _search = State(initialValue: initialText)
  }

  var body: some View {
    let shelves = Self.shelves(recipes: recipes, search: search)
    let typed = search.trimmingCharacters(in: .whitespacesAndNewlines)
    let exact = shelves.contains {
      $0.names.contains { BrowseItem.fold($0) == BrowseItem.fold(typed) }
    }
    NavigationStack {
      List {
        if !typed.isEmpty && !exact {
          Button {
            choose(typed)
          } label: {
            Label("Use “\(typed)”", systemImage: "plus")
          }
        }
        ForEach(shelves, id: \.title) { shelf in
          Section(shelf.title) {
            ForEach(shelf.names, id: \.self) { name in
              Button(name) { choose(name) }
                .foregroundStyle(.textPrimary)
            }
          }
        }
      }
      .scrollContentBackground(.hidden)
      .background(Color.dsBackground)
      .searchable(
        text: $search, placement: .navigationBarDrawer(displayMode: .always),
        prompt: "Search or type any ingredient"
      )
      .onSubmit(of: .search) { if !typed.isEmpty { choose(typed) } }
      .navigationTitle("Ingredient")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
      }
    }
    .lowLightTheme()
  }

  private func choose(_ name: String) {
    onPick(name)
    dismiss()
  }

  struct Shelf {
    let title: String
    let names: [String]
  }

  /// My Bar's shelves as names, narrowed to names containing every search word.
  static func shelves(
    recipes: [Recipe], search: String,
    catalog: any IngredientCatalog = StarterIngredientCatalog.shared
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
