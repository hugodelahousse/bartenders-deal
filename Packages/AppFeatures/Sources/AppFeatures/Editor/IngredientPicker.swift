import CatalogKit
import RecipeKit
import SwiftUI

/// Picks an ingredient name for the editor: My Bar's ingredient shelves (every ingredient the
/// library uses, each once), searchable, plus "Use “…”" for any name that isn't on them. While
/// searching, the ways recipes write an ingredient ("Fresh lime juice", "Lime wedge") are listed
/// under it, so a line can say exactly that.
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
    // "lime" is already on the list as "Limes".
    let exact = shelves.flatMap(\.rows).flatMap { [$0.name] + $0.forms }.contains {
      Self.spellings(BrowseItem.fold(typed)).contains(BrowseItem.fold($0))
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
            ForEach(shelf.rows, id: \.name) { row in
              ingredientRow(row.name)
              ForEach(row.forms, id: \.self) { form in
                formRow(form)
              }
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
          item: IngredientArtworkIndex.shared.item(named: name))
        Text(name)
      }
      .foregroundStyle(.textPrimary)
    }
  }

  /// A recipe's wording of the ingredient above it, indented under its name.
  private func formRow(_ name: String) -> some View {
    Button {
      choose(name)
    } label: {
      Text(name)
        .foregroundStyle(.textSecondary)
        .padding(.leading, IngredientArtworkIndex.width + Theme.Space.s)
    }
    .accessibilityIdentifier("picker.form.\(name)")
  }

  private func choose(_ name: String) {
    onPick(name)
    dismiss()
  }

  struct Shelf {
    let title: String
    let rows: [Row]
    var names: [String] { rows.map(\.name) }
  }

  /// One ingredient, and the recipe wordings shown under it while searching.
  struct Row: Equatable {
    let name: String
    var forms: [String] = []
  }

  /// My Bar's shelves, one row per ingredient, narrowed to those whose name or a recipe's
  /// wording of it contains every search word. Not searching, rows carry no wordings.
  static func shelves(
    recipes: [Recipe], search: String,
    catalog: any IngredientCatalog = BundledIngredientCatalog.shared
  ) -> [Shelf] {
    let words = BrowseItem.fold(search).split(whereSeparator: \.isWhitespace)
    // A word finds its plural too: "cherry" finds Cocktail cherries.
    func matches(_ text: String) -> Bool {
      let folded = BrowseItem.fold(text)
      return words.allSatisfy { word in spellings(String(word)).contains(where: folded.contains) }
    }
    let forms = words.isEmpty ? [:] : wordings(in: recipes, catalog: catalog)
    let grouped = Dictionary(grouping: catalog.keys(in: recipes), by: catalog.group(of:))
    return IngredientGroup.allCases.compactMap { group in
      let rows = (grouped[group] ?? []).compactMap { key -> Row? in
        let name = catalog.displayName(of: key)
        let all = forms[key] ?? []
        let shown = matches(name) ? all : all.filter(matches)
        guard matches(name) || !shown.isEmpty else { return nil }
        return Row(name: name, forms: shown)
      }
      .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
      return rows.isEmpty ? nil : Shelf(title: group.title, rows: rows)
    }
  }

  /// A name and its plurals: "lime" → limes, "cherry" → cherries.
  static func spellings(_ name: String) -> Set<String> {
    var result: Set<String> = [name, name + "s"]
    if name.hasSuffix("y") { result.insert(name.dropLast() + "ies") }
    return result
  }

  /// How recipes write each ingredient, under the key the shelves show for it (`Fresh lime
  /// juice` and `Lime wedge` under `lime`), sorted, without the shelf name's own spelling.
  /// Lines that name several ingredients ("Bourbon or rye whiskey") stay off the list.
  static func wordings(in recipes: [Recipe], catalog: any IngredientCatalog)
    -> [IngredientKey: [String]]
  {
    var seen = Set<String>()
    var result: [IngredientKey: [String]] = [:]
    for name in recipes.flatMap(\.ingredients).map(\.name) {
      let keys = catalog.keys(forIngredient: name)
      guard keys.count == 1 else { continue }
      let key = catalog.purchaseKey(for: keys[0])
      let spelling = CatalogKit.IngredientVocabulary.normalize(name)
      let shelfName = CatalogKit.IngredientVocabulary.normalize(catalog.displayName(of: key))
      guard !spellings(spelling).contains(shelfName),
        seen.insert("\(key.rawValue)|\(spelling)").inserted
      else { continue }
      result[key, default: []].append(name)
    }
    return result.mapValues {
      $0.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
  }
}
