import RecipeKit
import SwiftUI

extension EnvironmentValues {
  /// The user's bars, for "You can make this at …" on recipe detail. `nil` hides the hint.
  @Entry var bars: BarStore? = nil
}

/// Manage bars: pick the current one, add, rename, duplicate, delete, reorder.
///
/// Tap a row to make it current. Swipe or long-press a row for Duplicate / Rename / Delete; Edit
/// to drag rows into order.
struct BarsView: View {
  let model: MyBarModel
  @Environment(\.dismiss) private var dismiss
  @State private var editor: Editor?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  /// The add / rename alert's fields.
  private struct Editor: Identifiable {
    enum Kind { case add, rename(Bar.ID), duplicate(Bar.ID) }
    let kind: Kind
    var name: String
    var emoji: String
    let id = UUID()

    var title: String {
      switch kind {
      case .add: String(localized: "New bar", comment: "Title of the alert that adds a bar")
      case .rename:
        String(localized: "Rename bar", comment: "Title of the alert that renames a bar")
      case .duplicate:
        String(localized: "Duplicate bar", comment: "Title of the alert that copies a bar")
      }
    }
  }

  var body: some View {
    let bars = model.bars
    List {
      Section {
        ForEach(bars.bars) { bar in
          row(bar, isCurrent: bar.id == bars.currentID)
        }
        .onMove { bars.move(fromOffsets: $0, toOffset: $1) }
      } footer: {
        Text(
          "Each bar keeps its own ingredients. Tap one to switch; Ingredients edits the current bar."
        )
        .textStyle(.meta)
        .foregroundStyle(.textSecondary)
      }
    }
    .scrollContentBackground(.hidden)
    .background(Color.dsBackground)
    .navigationTitle("Bars")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .topBarLeading) { EditButton() }
      ToolbarItem(placement: .topBarTrailing) {
        Button("New bar", systemImage: "plus") {
          editor = Editor(kind: .add, name: "", emoji: "")
        }
        .accessibilityIdentifier("bars.add")
      }
      ToolbarItem(placement: .confirmationAction) {
        Button("Done") { dismiss() }
      }
    }
    .alert(
      editor?.title ?? "", isPresented: isEditing, presenting: editor
    ) { _ in
      TextField("Name", text: editorBinding(\.name))
      TextField("Emoji (optional)", text: editorBinding(\.emoji))
      Button("Cancel", role: .cancel) {}
      Button("Save") { commit() }
    }
  }

  private func row(_ bar: Bar, isCurrent: Bool) -> some View {
    let made = model.canMakeCount(bar.ingredients)
    let count = bar.ingredients.count
    let ingredients = String(
      localized: "\(count) ingredients", comment: "How many ingredients a bar holds")
    let makes = String(
      localized: "makes \(made) drinks", comment: "Bars list: how many drinks a bar makes")
    return Button {
      withAnimation(motion) { model.bars.select(bar.id) }
    } label: {
      HStack(spacing: Theme.Space.m) {
        Text(bar.emoji ?? "")
          .font(.title2)
          .frame(width: 36)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
          Text(bar.name).textStyle(.label).foregroundStyle(.textPrimary)
          Text(verbatim: "\(ingredients) · \(makes)")
            .textStyle(.meta)
            .foregroundStyle(.textSecondary)
        }
        Spacer(minLength: Theme.Space.s)
        if isCurrent {
          Image(systemName: "checkmark")
            .font(.body.weight(.semibold))
            .foregroundStyle(.accent)
        }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .listRowBackground(Color.dsSurface)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(isCurrent ? .isSelected : [])
    .accessibilityIdentifier("bars.row.\(bar.name)")
    .swipeActions(edge: .trailing) {
      if model.bars.bars.count > 1 {
        Button("Delete", systemImage: "trash", role: .destructive) { delete(bar) }
      }
      Button("Duplicate", systemImage: "plus.square.on.square") { startDuplicate(bar) }
        .tint(.accent)
    }
    .contextMenu {
      Button("Rename", systemImage: "pencil") {
        editor = Editor(kind: .rename(bar.id), name: bar.name, emoji: bar.emoji ?? "")
      }
      Button("Duplicate", systemImage: "plus.square.on.square") { startDuplicate(bar) }
      if model.bars.bars.count > 1 {
        Button("Delete", systemImage: "trash", role: .destructive) { delete(bar) }
      }
    }
  }

  private func startDuplicate(_ bar: Bar) {
    editor = Editor(
      kind: .duplicate(bar.id),
      name: String(localized: "\(bar.name) copy", comment: "Default name of a duplicated bar"),
      emoji: bar.emoji ?? "")
  }

  private func delete(_ bar: Bar) {
    withAnimation(motion) { model.bars.delete(bar.id) }
  }

  private var motion: Animation? {
    Theme.Motion.unlessReduced(Theme.Motion.snappy, reduceMotion: reduceMotion)
  }

  private var isEditing: Binding<Bool> {
    Binding(get: { editor != nil }, set: { if !$0 { editor = nil } })
  }

  private func editorBinding(_ field: WritableKeyPath<Editor, String>) -> Binding<String> {
    Binding(
      get: { editor?[keyPath: field] ?? "" },
      set: { editor?[keyPath: field] = $0 })
  }

  private func commit() {
    guard let editor else { return }
    let bars = model.bars
    withAnimation(motion) {
      switch editor.kind {
      case .add: bars.add(name: editor.name, emoji: editor.emoji)
      case .rename(let id): bars.rename(id, to: editor.name, emoji: editor.emoji)
      case .duplicate(let id):
        if let copy = bars.duplicate(id, name: editor.name) {
          bars.rename(copy.id, to: copy.name, emoji: editor.emoji)
        }
      }
    }
    self.editor = nil
  }
}

/// The current bar: a menu that switches bars and opens the bars manager (add, rename, delete).
/// Screens show it through `BarLine`.
struct BarMenu<Label: View>: View {
  let bars: BarStore
  let manage: () -> Void
  @ViewBuilder let label: () -> Label
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  init(bars: BarStore, manage: @escaping () -> Void, @ViewBuilder label: @escaping () -> Label) {
    self.bars = bars
    self.manage = manage
    self.label = label
  }

  var body: some View {
    Menu {
      items
    } label: {
      label()
    }
    .accessibilityLabel("Bar: \(bars.current.name)")
    .accessibilityIdentifier("bar.menu")
  }

  @ViewBuilder private var items: some View {
    Picker(
      "Bar",
      selection: Binding(
        get: { bars.currentID },
        set: { id in
          // Every list re-sorts for the new bar.
          withAnimation(Theme.Motion.unlessReduced(Theme.Motion.snappy, reduceMotion: reduceMotion))
          {
            bars.select(id)
          }
        })
    ) {
      ForEach(bars.bars) { bar in
        Text(bar.title).tag(bar.id)
      }
    }
    Divider()
    Button("Manage Bars…", systemImage: "square.stack", action: manage)
      .accessibilityIdentifier("bars.manage")
  }
}

/// The line under a screen's title that says which bar you're looking at: "Home ⌄ · 21
/// ingredients · can make 25". The bar's name opens `BarMenu` (switch bar, Manage Bars…). Recipes
/// and Ingredients both show it, so there's one way to switch bar, and switching in one switches
/// both. It presents the bars manager itself.
struct BarLine: View {
  let model: MyBarModel
  @State private var isManagingBars = false

  /// What follows the bar's name: "21 ingredients · can make 25".
  private var detail: String {
    let count = model.bar.count
    guard count > 0 else {
      return String(localized: "nothing in it yet", comment: "After the bar's name: an empty bar")
    }
    let drinks = model.results.canMake.count
    let ingredients = String(
      localized: "\(count) ingredients", comment: "How many ingredients a bar holds")
    let makes = String(
      localized: "can make \(drinks)", comment: "After the bar's name: how many drinks it makes")
    return "\(ingredients) · \(makes)"
  }

  var body: some View {
    HStack(spacing: 0) {
      BarMenu(bars: model.bars) {
        isManagingBars = true
      } label: {
        HStack(spacing: Theme.Space.xxs) {
          Text(model.bars.current.name)
          Image(systemName: "chevron.down")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.textSecondary)
        }
        .foregroundStyle(.textPrimary)
        .contentShape(Rectangle())
      }
      Text(" · \(detail)")
        .foregroundStyle(.textSecondary)
        .contentTransition(.numericText())
        .accessibilityLabel(detail)
    }
    .textStyle(.meta)
    .lineLimit(1)
    .sheet(isPresented: $isManagingBars) {
      NavigationStack { BarsView(model: model) }
        .presentationDetents([.medium, .large])
        .lowLightTheme()
    }
  }
}

/// "✓ Can make it at Home and Steven's" on a recipe (journey 2). The check is tungsten when the
/// current bar is one of them.
struct CanMakeAtLine: View {
  let names: [String]
  let includesCurrent: Bool

  var body: some View {
    let list = ListFormatter.localizedString(byJoining: names)
    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
      Image(systemName: "checkmark")
        .imageScale(.small)
        .foregroundStyle(includesCurrent ? Color.accent : Color.textSecondary)
        .accessibilityHidden(true)
      Text("Can make it at \(Text(list).foregroundStyle(Color.textPrimary))")
        .foregroundStyle(.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .textStyle(.meta)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Can make it at \(list)")
    .accessibilityIdentifier("detail.status")
  }
}

extension BarStore {
  /// Titles of the bars that have every required ingredient of `recipe`, in bar order.
  func bars(thatCanMake recipe: Recipe, matcher: BarMatcher = .init()) -> [Bar] {
    bars.filter { matcher.match(recipe, bar: $0.ingredients).canMake }
  }
}

#if DEBUG || AUTOMATION
/// Route fixtures: three bars of different sizes.
extension BarStore {
  static func threeBars(current: Int = 0) -> BarStore {
    let bars = [
      Bar(name: "Home", emoji: "🏠", ingredients: .homeBar),
      Bar(name: "Steven's", emoji: "🍸", ingredients: .wellStocked),
      Bar(
        name: "Cabin", emoji: "🏕️",
        ingredients: [
          "white-rum", "lime", "sugar", "mint", "soda-water", "tequila", "orange-liqueur",
        ]),
    ]
    return BarStore(.init(bars: bars, currentID: bars[current].id))
  }
}
#endif
