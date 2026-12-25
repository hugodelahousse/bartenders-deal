import RecipeKit
import SwiftUI

/// The recipe editor, shown in a sheet: name, description, method/glass/ice, ingredients
/// (quantity + unit + name, reorderable), taste, garnish and steps, then the drink as it will
/// look. On a new recipe, "describe it" (a toolbar icon) reads free text or dictation into the
/// empty fields.
///
/// Saves through the `RecipeLibrary` in the environment and hands the stored recipe to `onSave`.
struct RecipeEditorView: View {
  @State private var draft: RecipeDraft
  @State private var initial: RecipeDraft
  private let menuPhoto: UIImage?
  private let onSave: (Recipe) -> Void
  /// Sections a route can open scrolled to.
  enum StartSection: String { case ingredients, taste, method, preview }
  /// Routes: open scrolled to this section.
  var startsAt: StartSection?
  /// Reads free text into the form: the "describe it" control, for new recipes.
  private let describeParser: RecipeDraftParser?

  @Environment(RecipeLibrary.self) private var library: RecipeLibrary?
  @Environment(\.dismiss) private var dismiss
  @State private var menu: [MenuScanEntry]?
  @State private var describing: DescribeStart?
  @State private var editedServing: Set<RecipeDraft.UncertainField> = []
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

  /// The "describe it" sheet's starting state.
  struct DescribeStart: Identifiable {
    var text = ""
    /// Routes: open showing this problem.
    var problem: String?
    var id: String { "describe" }
  }

  /// - Parameters:
  ///   - describeParser: offers "describe it" (free text and dictation into the form) on a new
  ///     recipe; `nil` hides it.
  ///   - describing: open with the "describe it" sheet showing (routes).
  ///   - volumeUnit: what new ingredient lines start in.
  init(
    draft: RecipeDraft, startsAt: StartSection? = nil, describeParser: RecipeDraftParser? = nil,
    describing: DescribeStart? = nil, menuPhoto: UIImage? = nil,
    volumeUnit: VolumeUnit = .preferred, onSave: @escaping (Recipe) -> Void = { _ in }
  ) {
    var draft = draft
    draft.startLines(in: volumeUnit.measureUnit)
    self.startsAt = startsAt
    self.menuPhoto = menuPhoto
    _draft = State(initialValue: draft)
    _describing = State(initialValue: describing)
    _initial = State(initialValue: draft)
    self.describeParser = draft.mode == .new ? describeParser : nil
    self.onSave = onSave
  }

  /// "+": a blank new recipe, with "describe it" a tap away.
  init(newFrom recipes: [Recipe], onSave: @escaping (Recipe) -> Void) {
    self.init(draft: .new(), describeParser: RecipeDraftParser(recipes: recipes), onSave: onSave)
  }

  var body: some View {
    NavigationStack {
      ScrollViewReader { proxy in
        Form {
          remixOf
          reviewNotice
          Section {
            TextField("Name", text: $draft.name)
              .textStyle(.ingredient)
              .focused($focus, equals: .name)
              .submitLabel(.next)
              .accessibilityLabel("Name")
              .accessibilityIdentifier("editor.name")
              .reviewHighlight(draft.uncertain.contains(.name))
            TextField("Short description (optional)", text: $draft.summary, axis: .vertical)
              .lineLimit(1...4)
              .accessibilityLabel("Short description")
              .accessibilityIdentifier("editor.summary")
          }
          drinkSection
          ingredientsSection
          tasteSection
          garnishSection
          stepsSection
          leftoversSection
          preview
        }
        .onAppear {
          if let startsAt { proxy.scrollTo(startsAt.rawValue, anchor: UnitPoint(x: 0, y: 0.15)) }
        }
      }
      .readableRows()
      .scrollContentBackground(.hidden)
      .background(Color.dsBackground)
      .scrollDismissesKeyboard(.interactively)
      .navigationDestination(item: $menu) { entries in
        MenuScanView(entries: entries) { saved in
          dismiss()
          onSave(saved)
        }
      }
      .navigationTitle(title)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel", systemImage: "xmark") {
            if shouldConfirmDiscard {
              confirmsDiscard = true
            } else {
              dismiss()
            }
          }
        }
        if describeParser != nil {
          ToolbarItemGroup(placement: .primaryAction) {
            if draft == initial, draft.sourceText == nil {
              MenuScanButton { entries in
                focus = nil
                menu = entries
              } label: {
                Label("Scan Menu", systemImage: "text.viewfinder").labelStyle(.iconOnly)
              }
              .accessibilityIdentifier("editor.menu")
              .accessibilityHint("Draft recipes from a photo of a cocktail menu")
            }
            Button {
              focus = nil
              describing = DescribeStart()
            } label: {
              Label("Describe It", systemImage: "text.bubble")
            }
            .accessibilityIdentifier("editor.describe")
            .accessibilityHint(
              "Type, dictate or paste the recipe, or a link to it, to fill in the empty fields")
          }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save", systemImage: "checkmark", action: save)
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
      .sheet(item: $describing) { start in
        if let describeParser {
          DescribeRecipeSheet(
            parser: describeParser,
            importer: RecipeURLImporter(
              parser: describeParser, knownNames: library?.recipes.map(\.name) ?? []),
            start: start
          ) { result in
            switch result {
            case .text(let parsed): draft.fill(fromText: parsed, keeping: editedServing)
            case .page(let imported): fill(from: imported)
            }
          }
          .presentationDetents([.medium, .large])
        }
      }
      .sheet(item: $picking) { target in
        IngredientPicker(
          initialText: pickerText(for: target), recipes: library?.recipes ?? []
        ) { name in
          pick(name, for: target)
        }
      }
    }
    .interactiveDismissDisabled(shouldConfirmDiscard)
    .onChange(of: Reviewed(draft)) { old, new in
      // A page was just read in: those values are its guesses, not the user's answers.
      guard old.sourceURL == new.sourceURL else { return }
      if old.name != new.name { draft.uncertain.remove(.name) }
      if old.technique != new.technique { draft.uncertain.remove(.technique) }
      if old.glass != new.glass { draft.uncertain.remove(.glass) }
      if old.ice != new.ice { draft.uncertain.remove(.ice) }
      if old.steps != new.steps { draft.uncertain.remove(.steps) }
    }
    .onChange(of: draft.ingredients + draft.garnishes) { old, new in
      // A line the user touched has been reviewed.
      let before = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
      for line in new where before[line.id].map({ $0 != line }) ?? false {
        draft.uncertain.remove(.line(line.id))
      }
    }
  }

  /// The fields whose highlight goes once the user changes them.
  private struct Reviewed: Equatable {
    var name: String
    var technique: Technique
    var glass: RecipeKit.Glass
    var ice: Ice
    var steps: [RecipeDraft.Step]
    var sourceURL: URL?

    init(_ draft: RecipeDraft) {
      name = draft.name
      technique = draft.technique
      glass = draft.glass
      ice = draft.ice
      steps = draft.steps
      sourceURL = draft.sourceURL
    }
  }

  /// An untouched form becomes the page's recipe, guesses included, like a menu draft. One the
  /// user started keeps what they filled in.
  private func fill(from page: RecipeURLImporter.Imported) {
    if draft == initial, editedServing.isEmpty {
      draft = RecipeDraft(imported: page, id: draft.id)
    } else {
      draft.fill(fromText: page.recipe, keeping: editedServing)
      draft.sourceURL = page.url
    }
  }

  // A menu draft can be reopened from the list until the user edits it.
  private var shouldConfirmDiscard: Bool {
    draft != initial || (draft.sourceText != nil && menuPhoto == nil)
  }

  // MARK: Free-text review

  /// Why the text wasn't filled in, or a reminder to check the highlighted guesses.
  @ViewBuilder private var reviewNotice: some View {
    if let notice = draft.notice {
      Section {
        if let menuPhoto {
          Image(uiImage: menuPhoto)
            .resizable().scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: 160)
            .listRowInsets(EdgeInsets())
            .accessibilityLabel("Original menu entry")
        }
        Label(notice, systemImage: "exclamationmark.bubble")
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          .accessibilityIdentifier("editor.notice")
      }
    } else if !draft.uncertain.isEmpty || (draft.mode == .new && draft.sourceURL != nil) {
      Section {
        Label {
          Text(reviewReminder)
        } icon: {
          Image(systemName: draft.sourceURL == nil ? "sparkles" : "link").foregroundStyle(.accent)
        }
        .textStyle(.meta)
        .foregroundStyle(.textSecondary)
        .accessibilityIdentifier("editor.review")
      }
    }
  }

  /// "Filled in from punchdrink.com. Check the highlighted fields before saving."
  private var reviewReminder: String {
    let checksAll = draft.uncertain.isEmpty
    guard let url = draft.sourceURL else {
      return checksAll
        ? String(localized: "Filled in from your text. Check it before saving.")
        : String(localized: "Filled in from your text. Check the highlighted fields before saving.")
    }
    let host = RecipeURLImporter.displayHost(url)
    return checksAll
      ? String(
        localized: "Filled in from \(host). Check it before saving.",
        comment: "Editor notice after importing a recipe page; the placeholder is the site's name")
      : String(
        localized: "Filled in from \(host). Check the highlighted fields before saving.",
        comment: "Editor notice after importing a recipe page; the placeholder is the site's name")
  }

  /// Text the parser couldn't place, saved as a note so nothing is lost.
  @ViewBuilder private var leftoversSection: some View {
    if let note = draft.pendingNote {
      Section {
        TextField(
          "Note", text: Binding(get: { note }, set: { draft.pendingNote = $0 }),
          axis: .vertical)
      } header: {
        Text(
          draft.sourceURL == nil
            ? String(localized: "From your text", comment: "Editor section header: leftover text")
            : String(localized: "From the page", comment: "Editor section header: leftover text"))
      } footer: {
        Text("Didn't fit a field. Saved as a note with the recipe; clear it to drop it.")
      }
    }
  }

  private var title: String {
    switch draft.mode {
    case .new: String(localized: "New Recipe")
    case .remix: String(localized: "Remix", comment: "Editor title when remixing a recipe (noun)")
    case .edit: String(localized: "Edit Recipe")
    }
  }

  // MARK: Sections

  /// "Remix of Negroni", above the form.
  @ViewBuilder private var remixOf: some View {
    if case .remix(let parentID) = draft.mode, let parent = library?.recipe(id: parentID) {
      Section {
        Label("Remix of \(parent.name)", systemImage: "arrow.triangle.branch")
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
      }
    }
  }

  /// The drink as it will look, at the end of the form like make mode's finish screen: the
  /// recipe's art in the current style, whole and centred, with its name. Redrawn as the glass,
  /// ice and ingredients change.
  private var preview: some View {
    let recipe = draft.recipe()
    return Section {
      VStack(spacing: Theme.Space.l) {
        ArtworkView(.recipeCentered(recipe))
          .frame(width: 160, height: 186)
        Text(
          recipe.name.isEmpty
            ? String(localized: "Your drink", comment: "Editor preview of a drink with no name yet")
            : recipe.name
        )
        .textStyle(.display)
        .foregroundStyle(recipe.name.isEmpty ? Color.textTertiary : Color.textPrimary)
        .multilineTextAlignment(.center)
      }
      .frame(maxWidth: .infinity)
      .padding(.vertical, Theme.Space.xl)
      .listRowBackground(Color.clear)
      .accessibilityHidden(true)
      .id(RecipeEditorView.StartSection.preview.rawValue)
    }
  }

  private var drinkSection: some View {
    Section("Drink") {
      DrinkPicker(
        String(localized: "Method", comment: "Editor picker: shake, stir, build…"),
        value: RecipeFormatting.participle(draft.technique),
        selection: servingBinding(\.technique, field: .technique)
      ) {
        ForEach(Technique.allCases, id: \.self) {
          Text(RecipeFormatting.participle($0)).tag($0)
        }
      }
      .reviewHighlight(draft.uncertain.contains(.technique))
      DrinkPicker(
        String(localized: "Glass", comment: "Editor picker: the drink's glass"),
        value: RecipeDetailText.glass(draft.glass),
        selection: servingBinding(\.glass, field: .glass)
      ) {
        ForEach(Glass.allCases, id: \.self) { Text(RecipeDetailText.glass($0)).tag($0) }
      }
      .reviewHighlight(draft.uncertain.contains(.glass))
      DrinkPicker(
        String(localized: "Ice", comment: "Editor picker: the drink's ice"),
        value: RecipeDetailText.ice(draft.ice), selection: servingBinding(\.ice, field: .ice)
      ) {
        ForEach(Ice.allCases, id: \.self) { Text(RecipeDetailText.ice($0)).tag($0) }
      }
      .reviewHighlight(draft.uncertain.contains(.ice))
    }
  }

  private var tasteSection: some View {
    Section {
      TasteInput(taste: $draft.taste, suggestion: draft.suggestedTaste)
    } header: {
      Text("Taste").id(RecipeEditorView.StartSection.taste.rawValue)
    }
  }

  private var ingredientsSection: some View {
    Section {
      ForEach($draft.ingredients) { $line in
        IngredientLineRow(line: $line, focus: $focus) {
          picking = .line(line.id)
        }
        .reviewHighlight(draft.uncertain.contains(.line(line.id)))
      }
      .onMove { draft.ingredients.move(fromOffsets: $0, toOffset: $1) }
      .onDelete { draft.ingredients.remove(atOffsets: $0) }
      Button {
        picking = .newIngredient
      } label: {
        Label("Add ingredient", systemImage: "plus")
      }
    } header: {
      Text("Ingredients").id("ingredients")
    } footer: {
      Text("Hold and drag to reorder. Swipe to delete.")
    }
  }

  private var garnishSection: some View {
    Section("Garnish") {
      ForEach($draft.garnishes) { $line in
        TextField("Garnish, e.g. Orange peel", text: $line.name)
          .focused($focus, equals: .garnish(line.id))
          .reviewHighlight(draft.uncertain.contains(.line(line.id)))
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
    Section {
      ForEach(Array($draft.steps.enumerated()), id: \.element.id) { index, $step in
        // Same number and text styles as the recipe page's method (`MethodStepRow`). A
        // multi-line text field reports no usable first baseline, so the number is set in the
        // field's first line instead: a hidden copy of the step's first line carries the
        // baseline the numeral aligns to.
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.m) {
          Text("\(index + 1)")
            .textStyle(.quantity)
            .foregroundStyle(.accent)
            .frame(minWidth: 20, alignment: .leading)
            .accessibilityHidden(true)
          TextField("Step", text: $step.text, axis: .vertical)
            .textStyle(.step)
            .focused($focus, equals: .step(step.id))
            .accessibilityLabel("Step \(index + 1)")
            .alignmentGuide(.firstTextBaseline) { $0[.firstTextBaseline] }
        }
        .reviewHighlight(draft.uncertain.contains(.steps))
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
    } header: {
      Text("Method").id(RecipeEditorView.StartSection.method.rawValue)
    }
  }

  // MARK: Actions

  private func servingBinding<Value>(
    _ keyPath: WritableKeyPath<RecipeDraft, Value>, field: RecipeDraft.UncertainField
  ) -> Binding<Value> {
    Binding(
      get: { draft[keyPath: keyPath] },
      set: { value in
        if draft.mode == .new { editedServing.insert(field) }
        draft[keyPath: keyPath] = value
      })
  }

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
        let line = RecipeDraft.Line(name: name, unit: .measure(draft.newLineUnit))
        draft.ingredients.append(line)
        focus = .quantity(line.id)
      }
    }
  }

  private func save() {
    guard let library else { return }
    do {
      let saved = try library.save(draft.recipe())
      if let note = draft.pendingNote?.trimmingCharacters(in: .whitespacesAndNewlines),
        !note.isEmpty
      {
        _ = try? library.addNote(note, to: saved.id)
      }
      dismiss()
      onSave(saved)
    } catch {
      saveError = error.localizedDescription
    }
  }
}

/// A choice in the Drink section: the system's row, name and value side by side. At the accessibility
/// sizes the value goes under the name, where it has the whole width and can wrap.
private struct DrinkPicker<Value: Hashable, Options: View>: View {
  let title: String
  /// The chosen option's name.
  let value: String
  @Binding var selection: Value
  let options: Options
  @Environment(\.dynamicTypeSize) private var typeSize

  init(
    _ title: String, value: String, selection: Binding<Value>,
    @ViewBuilder options: () -> Options
  ) {
    self.title = title
    self.value = value
    _selection = selection
    self.options = options()
  }

  var body: some View {
    if typeSize.isAccessibilitySize {
      Menu {
        Picker(title, selection: $selection) { options }
      } label: {
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
          Text(title).foregroundStyle(.textPrimary)
          HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
            Text(value).multilineTextAlignment(.leading)
            Image(systemName: "chevron.up.chevron.down").imageScale(.small)
          }
          .foregroundStyle(.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
      }
      .accessibilityLabel(title)
      .accessibilityValue(value)
    } else {
      Picker(title, selection: $selection) { options }
    }
  }
}

/// "[30] [ml ⌄] Gin ›": quantity field, unit menu, and the name, which opens the picker.
private struct IngredientLineRow: View {
  @Binding var line: RecipeDraft.Line
  var focus: FocusState<RecipeEditorView.Field?>.Binding
  let pickName: () -> Void
  @Environment(\.dynamicTypeSize) private var typeSize

  private var isLarge: Bool { typeSize.isAccessibilitySize }

  var body: some View {
    // At the accessibility sizes the name goes under the amount, so both read whole.
    let row =
      isLarge
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.xs))
      : AnyLayout(HStackLayout(spacing: Theme.Space.s))
    row {
      HStack(spacing: Theme.Space.s) {
        if line.unit.takesQuantity {
          TextField(line.unit == .measure(.ml) ? "30" : "1", text: $line.quantity)
            .keyboardType(.numbersAndPunctuation)
            .multilineTextAlignment(isLarge ? .leading : .trailing)
            .textStyle(.quantity)
            .foregroundStyle(.accent)
            .frame(width: isLarge ? 120 : 52)
            .focused(focus, equals: .quantity(line.id))
            .accessibilityLabel(
              line.name.isEmpty
                ? String(localized: "Quantity of ingredient")
                : String(localized: "Quantity of \(line.name)"))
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
      }
      Button(action: pickName) {
        HStack {
          Text(line.name.isEmpty ? String(localized: "Choose ingredient") : line.name)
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

#if DEBUG || AUTOMATION
/// The editor for `Routes`, over `Fixtures.myLibrary` (Save would write to that in-memory store).
/// Drafts get fixed IDs so the plate art is the same every run.
struct EditorRoute: View {
  let draft: RecipeDraft
  var startsAt: RecipeEditorView.StartSection?
  var describing: RecipeEditorView.DescribeStart?

  init(
    _ draft: RecipeDraft, startsAt: RecipeEditorView.StartSection? = nil,
    describing: RecipeEditorView.DescribeStart? = nil
  ) {
    self.draft = draft
    self.startsAt = startsAt
    self.describing = describing
  }

  var body: some View {
    RecipeEditorView(
      draft: draft, startsAt: startsAt, describeParser: .heuristicOnly(), describing: describing
    )
    .environment(Fixtures.myLibrary)
  }
}
#endif

extension View {
  /// Tints a form row that the free-text parser guessed, until the user edits it. Not the
  /// accent: that's the quantities' colour, and the rows hold quantities. Riso prints it in its
  /// second ink (the pink under the titles); Low Light lifts the row a step.
  func reviewHighlight(_ isOn: Bool) -> some View {
    listRowBackground(isOn ? Self.reviewTint : nil)
      .accessibilityHint(isOn ? Text("Filled in automatically; check it") : Text(""))
  }

  static var reviewTint: Color {
    (Skin.current == .riso
      ? RisoPalette.fluorescentPink.opacity(0.2) : Palette.text.opacity(0.1)).color
  }
}
