import RecipeKit
import SwiftUI

/// The recipe editor, shown in a sheet: name, description, method/glass/ice, ingredients
/// (quantity + unit + name, reorderable), garnish and steps. The drawing at the top is the
/// recipe's procedural art, redrawn as the glass, ice and ingredients change.
///
/// Saves through the `RecipeLibrary` in the environment and hands the stored recipe to `onSave`.
struct RecipeEditorView: View {
  @State private var draft: RecipeDraft
  private let initial: RecipeDraft
  private let onSave: (Recipe) -> Void

  @Environment(RecipeLibrary.self) private var library: RecipeLibrary?
  @Environment(\.dismiss) private var dismiss
  @State private var picking: PickerTarget?
  @State private var confirmsDiscard = false
  @State private var saveError: String?
  @FocusState private var focus: Field?

  enum Field: Hashable {
    case name
    case quantity(UUID)
    case garnish(UUID)
    case step(UUID)
  }

  /// Which line the ingredient picker fills: an existing one, or a new one to append.
  enum PickerTarget: Identifiable {
    case line(UUID)
    case newIngredient
    var id: String {
      switch self {
      case .line(let id): id.uuidString
      case .newIngredient: "new"
      }
    }
  }

  init(draft: RecipeDraft, onSave: @escaping (Recipe) -> Void = { _ in }) {
    _draft = State(initialValue: draft)
    initial = draft
    self.onSave = onSave
  }

  var body: some View {
    NavigationStack {
      Form {
        preview
        Section {
          TextField("Name", text: $draft.name)
            .textStyle(.ingredient)
            .focused($focus, equals: .name)
            .submitLabel(.next)
            .accessibilityIdentifier("editor.name")
          TextField("Short description (optional)", text: $draft.summary, axis: .vertical)
            .lineLimit(1...4)
            .accessibilityIdentifier("editor.summary")
        }
        drinkSection
        ingredientsSection
        garnishSection
        stepsSection
      }
      .scrollContentBackground(.hidden)
      .background(Color.dsBackground)
      .scrollDismissesKeyboard(.interactively)
      .navigationTitle(title)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") {
            if draft != initial { confirmsDiscard = true } else { dismiss() }
          }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save", action: save)
            .disabled(!draft.canSave || library == nil)
            .accessibilityIdentifier("editor.save")
        }
      }
      .confirmationDialog(
        "Discard your changes?", isPresented: $confirmsDiscard, titleVisibility: .visible
      ) {
        Button("Discard changes", role: .destructive) { dismiss() }
        Button("Keep editing", role: .cancel) {}
      }
      .alert(
        "Couldn't save",
        isPresented: Binding(get: { saveError != nil }, set: { _ in saveError = nil })
      ) {
        Button("OK", role: .cancel) {}
      } message: {
        Text(saveError ?? "")
      }
      .sheet(item: $picking) { target in
        IngredientPicker(
          initialText: pickerText(for: target), recipes: library?.recipes ?? []
        ) { name in
          pick(name, for: target)
        }
      }
    }
    .interactiveDismissDisabled(draft != initial)
  }

  private var title: String {
    switch draft.mode {
    case .new: "New Recipe"
    case .remix: "Remix"
    case .edit: "Edit Recipe"
    }
  }

  // MARK: Sections

  private var preview: some View {
    Section {
      ZStack(alignment: .bottomLeading) {
        ArtworkView(.placeholder(PlaceholderArt(recipe: draft.recipe())))
          .frame(height: 200)
          .frame(maxWidth: .infinity)
          .clipped()
        if case .remix(let parentID) = draft.mode, let parent = library?.recipe(id: parentID) {
          Label("Remix of \(parent.name)", systemImage: "arrow.triangle.branch")
            .textStyle(.meta)
            .foregroundStyle(.textSecondary)
            .padding(Theme.Space.m)
        }
      }
      .listRowInsets(EdgeInsets())
      .accessibilityHidden(true)
    }
  }

  private var drinkSection: some View {
    Section("Drink") {
      Picker("Method", selection: $draft.technique) {
        ForEach(Technique.allCases, id: \.self) {
          Text(RecipeFormatting.participle($0)).tag($0)
        }
      }
      Picker("Glass", selection: $draft.glass) {
        ForEach(Glass.allCases, id: \.self) { Text(RecipeDetailText.glass($0)).tag($0) }
      }
      Picker("Ice", selection: $draft.ice) {
        ForEach(Ice.allCases, id: \.self) { Text(RecipeDetailText.ice($0)).tag($0) }
      }
    }
  }

  private var ingredientsSection: some View {
    Section {
      ForEach($draft.ingredients) { $line in
        IngredientLineRow(line: $line, focus: $focus) { picking = .line(line.id) }
      }
      .onMove { draft.ingredients.move(fromOffsets: $0, toOffset: $1) }
      .onDelete { draft.ingredients.remove(atOffsets: $0) }
      Button {
        picking = .newIngredient
      } label: {
        Label("Add ingredient", systemImage: "plus")
      }
    } header: {
      Text("Ingredients")
    } footer: {
      Text("Hold and drag to reorder. Swipe to delete.")
    }
  }

  private var garnishSection: some View {
    Section("Garnish") {
      ForEach($draft.garnishes) { $line in
        TextField("Garnish, e.g. Orange peel", text: $line.name)
          .focused($focus, equals: .garnish(line.id))
      }
      .onMove { draft.garnishes.move(fromOffsets: $0, toOffset: $1) }
      .onDelete { draft.garnishes.remove(atOffsets: $0) }
      Button {
        let line = RecipeDraft.Line(unit: .none)
        draft.garnishes.append(line)
        focus = .garnish(line.id)
      } label: {
        Label("Add garnish", systemImage: "plus")
      }
    }
  }

  private var stepsSection: some View {
    Section("Method") {
      ForEach(Array($draft.steps.enumerated()), id: \.element.id) { index, $step in
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.m) {
          Text("\(index + 1)")
            .textStyle(.quantity)
            .foregroundStyle(.accent)
            .frame(minWidth: 20, alignment: .leading)
          TextField("Step", text: $step.text, axis: .vertical)
            .focused($focus, equals: .step(step.id))
        }
      }
      .onMove { draft.steps.move(fromOffsets: $0, toOffset: $1) }
      .onDelete { draft.steps.remove(atOffsets: $0) }
      Button {
        let step = RecipeDraft.Step()
        draft.steps.append(step)
        focus = .step(step.id)
      } label: {
        Label("Add step", systemImage: "plus")
      }
    }
  }

  // MARK: Actions

  private func pickerText(for target: PickerTarget) -> String {
    guard case .line(let id) = target else { return "" }
    return draft.ingredients.first { $0.id == id }?.name ?? ""
  }

  private func pick(_ name: String, for target: PickerTarget) {
    switch target {
    case .line(let id):
      if let index = draft.ingredients.firstIndex(where: { $0.id == id }) {
        draft.ingredients[index].name = name
      }
    case .newIngredient:
      if let index = draft.ingredients.firstIndex(where: { $0.trimmedName.isEmpty }) {
        draft.ingredients[index].name = name
        focus = .quantity(draft.ingredients[index].id)
      } else {
        let line = RecipeDraft.Line(name: name)
        draft.ingredients.append(line)
        focus = .quantity(line.id)
      }
    }
  }

  private func save() {
    guard let library else { return }
    do {
      let saved = try library.save(draft.recipe())
      dismiss()
      onSave(saved)
    } catch {
      saveError = error.localizedDescription
    }
  }
}

/// "[30] [ml ⌄] Gin ›": quantity field, unit menu, and the name, which opens the picker.
private struct IngredientLineRow: View {
  @Binding var line: RecipeDraft.Line
  var focus: FocusState<RecipeEditorView.Field?>.Binding
  let pickName: () -> Void

  var body: some View {
    HStack(spacing: Theme.Space.s) {
      if line.unit.takesQuantity {
        TextField("30", text: $line.quantity)
          .keyboardType(.numbersAndPunctuation)
          .multilineTextAlignment(.trailing)
          .textStyle(.quantity)
          .foregroundStyle(.accent)
          .frame(width: 52)
          .focused(focus, equals: .quantity(line.id))
          .accessibilityLabel("Quantity of \(line.name.isEmpty ? "ingredient" : line.name)")
      }
      Menu {
        Picker("Unit", selection: $line.unit) {
          ForEach(LineUnit.choices) { Text($0.title).tag($0) }
        }
      } label: {
        HStack(spacing: 2) {
          Text(line.unit.shortTitle)
          Image(systemName: "chevron.up.chevron.down").imageScale(.small)
        }
        .textStyle(.unit)
        .foregroundStyle(.textSecondary)
        .fixedSize()
      }
      .accessibilityLabel("Unit")
      .accessibilityValue(line.unit.title)
      Button(action: pickName) {
        HStack {
          Text(line.name.isEmpty ? "Choose ingredient" : line.name)
            .foregroundStyle(line.name.isEmpty ? Color.textTertiary : Color.textPrimary)
            .lineLimit(2)
          Spacer(minLength: 0)
          Image(systemName: "chevron.right")
            .imageScale(.small)
            .foregroundStyle(.textTertiary)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityHint("Choose from your bar's ingredients or type any name")
    }
  }
}

/// The editor for `Routes`, over `Fixtures.myLibrary` (Save would write to that in-memory store).
/// Drafts get fixed IDs so the procedural art is the same every run.
struct EditorRoute: View {
  let draft: RecipeDraft

  init(_ draft: RecipeDraft) { self.draft = draft }

  var body: some View {
    RecipeEditorView(draft: draft).environment(Fixtures.myLibrary)
  }
}
