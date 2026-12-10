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
  /// Sections a route can open scrolled to.
  enum StartSection: String { case ingredients, taste }
  /// Routes: open scrolled to this section.
  var startsAt: StartSection?
  private let transcriptParser: (any RecipeTranscriptParser)?

  @Environment(RecipeLibrary.self) private var library: RecipeLibrary?
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var scenePhase
  @State private var voice: RecipeVoiceSession
  @State private var showsTranscript = false
  @State private var parsing = RecipeVoiceParsing()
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

  init(
    draft: RecipeDraft, startsAt: StartSection? = nil, voice: RecipeVoiceSession? = nil,
    transcriptParser: (any RecipeTranscriptParser)? = nil,
    onSave: @escaping (Recipe) -> Void = { _ in }
  ) {
    self.startsAt = startsAt
    _draft = State(initialValue: draft)
    _voice = State(
      initialValue: voice
        ?? RecipeVoiceSession(
          mode: draft.mode, preference: StoredRecipeVoicePreference(),
          permissions: DeviceRecipeVoicePermissions(), capture: DeviceRecipeVoiceCapture(),
          offersAutomatically: false))
    initial = draft
    self.transcriptParser = transcriptParser
    self.onSave = onSave
  }

  var body: some View {
    NavigationStack {
      ScrollViewReader { proxy in
        Form {
          preview
          if voice.allowsVoice, voice.transcript == nil { voiceSection }
          if parsing.isRunning {
            Section {
              ProgressView("Filling recipe fields…")
              Button("Keep typing instead", action: parsing.cancel)
            }
          }
          reviewNotice
          Section {
            TextField("Name", text: manualDraft.name)
              .textStyle(.ingredient)
              .focused($focus, equals: .name)
              .submitLabel(.next)
              .accessibilityIdentifier("editor.name")
              .reviewHighlight(draft.uncertain.contains(.name))
            TextField("Short description (optional)", text: manualDraft.summary, axis: .vertical)
              .lineLimit(1...4)
              .accessibilityIdentifier("editor.summary")
          }
          drinkSection
          ingredientsSection
          tasteSection
          garnishSection
          stepsSection
          leftoversSection
          if voice.allowsVoice, voice.transcript != nil { voiceSection }
        }
        .onAppear {
          if let startsAt { proxy.scrollTo(startsAt.rawValue, anchor: UnitPoint(x: 0, y: 0.15)) }
        }
      }
      .scrollContentBackground(.hidden)
      .background(Color.dsBackground)
      .scrollDismissesKeyboard(.interactively)
      .navigationTitle(title)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") {
            if draft != initial || draft.sourceText != nil {
              confirmsDiscard = true
            } else {
              dismiss()
            }
          }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save", action: save)
            .disabled(!draft.canSave || library == nil || parsing.isRunning)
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
    .disabled(voice.phase != .form)
    .accessibilityHidden(voice.phase != .form)
    .overlay {
      if voice.phase != .form {
        RecipeVoiceOverlay(voice: voice)
      }
    }
    .interactiveDismissDisabled(draft != initial || draft.sourceText != nil || voice.phase != .form)
    .screenshotPending(parsing.isRunning)
    .onChange(of: voice.transcriptRevision, initial: true) {
      if voice.transcriptRevision != nil { fillFromTranscript() }
    }
    .onDisappear {
      voice.stop()
      parsing.cancel()
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .background {
        voice.stop()
        parsing.cancel()
      }
    }
    .onChange(of: draft.name) { draft.uncertain.remove(.name) }
    .onChange(of: draft.technique) { draft.uncertain.remove(.technique) }
    .onChange(of: draft.glass) { draft.uncertain.remove(.glass) }
    .onChange(of: draft.ice) { draft.uncertain.remove(.ice) }
    .onChange(of: draft.steps) { draft.uncertain.remove(.steps) }
    .onChange(of: draft.ingredients + draft.garnishes) { old, new in
      // A line the user touched has been reviewed.
      let before = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
      for line in new where before[line.id].map({ $0 != line }) ?? false {
        draft.uncertain.remove(.line(line.id))
      }
    }
  }

  // MARK: Free-text review

  /// Why the text wasn't filled in, or a reminder to check the highlighted guesses.
  @ViewBuilder private var reviewNotice: some View {
    if let notice = draft.notice {
      Section {
        Label(notice, systemImage: "exclamationmark.bubble")
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          .accessibilityIdentifier("editor.notice")
      }
    } else if !draft.uncertain.isEmpty {
      Section {
        Label {
          Text("Filled in from your text. Check the highlighted fields before saving.")
        } icon: {
          Image(systemName: "sparkles").foregroundStyle(.accent)
        }
        .textStyle(.meta)
        .foregroundStyle(.textSecondary)
        .accessibilityIdentifier("editor.review")
      }
    }
  }

  /// Text the parser couldn't place, saved as a note so nothing is lost.
  @ViewBuilder private var leftoversSection: some View {
    if let note = draft.pendingNote {
      Section {
        TextField(
          "Note", text: Binding(get: { note }, set: { manualDraft.wrappedValue.pendingNote = $0 }),
          axis: .vertical)
      } header: {
        Text("From your text")
      } footer: {
        Text("Didn't fit a field. Saved as a note with the recipe; clear it to drop it.")
      }
    }
  }

  private var title: String {
    switch draft.mode {
    case .new: "New Recipe"
    case .remix: "Remix"
    case .edit: "Edit Recipe"
    }
  }

  // MARK: Sections

  private var voiceSection: some View {
    Section {
      if let transcript = voice.transcript {
        DisclosureGroup("Transcript reference", isExpanded: $showsTranscript) {
          Text(transcript)
            .foregroundStyle(.textPrimary)
            .textSelection(.enabled)
          Text("Only available while editing this recipe.")
            .textStyle(.meta)
            .foregroundStyle(.textSecondary)
        }
      }
      Button {
        focus = nil
        parsing.cancel()
        voice.offerAgain()
      } label: {
        Label("Read recipe aloud", systemImage: "mic")
      }
      .accessibilityIdentifier("editor.voice.offer")
      .accessibilityHint("Opens voice capture and enables voice offers for new recipes")
    }
  }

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
      Picker("Method", selection: servingBinding(\.technique, field: .technique)) {
        ForEach(Technique.allCases, id: \.self) {
          Text(RecipeFormatting.participle($0)).tag($0)
        }
      }
      .reviewHighlight(draft.uncertain.contains(.technique))
      Picker("Glass", selection: servingBinding(\.glass, field: .glass)) {
        ForEach(Glass.allCases, id: \.self) { Text(RecipeDetailText.glass($0)).tag($0) }
      }
      .reviewHighlight(draft.uncertain.contains(.glass))
      Picker("Ice", selection: servingBinding(\.ice, field: .ice)) {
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
      ForEach(manualDraft.ingredients) { $line in
        IngredientLineRow(line: $line, focus: $focus) {
          parsing.cancel()
          picking = .line(line.id)
        }
        .reviewHighlight(draft.uncertain.contains(.line(line.id)))
      }
      .onMove { manualDraft.wrappedValue.ingredients.move(fromOffsets: $0, toOffset: $1) }
      .onDelete { manualDraft.wrappedValue.ingredients.remove(atOffsets: $0) }
      Button {
        parsing.cancel()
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
      ForEach(manualDraft.garnishes) { $line in
        TextField("Garnish, e.g. Orange peel", text: $line.name)
          .focused($focus, equals: .garnish(line.id))
          .reviewHighlight(draft.uncertain.contains(.line(line.id)))
      }
      .onMove { manualDraft.wrappedValue.garnishes.move(fromOffsets: $0, toOffset: $1) }
      .onDelete { manualDraft.wrappedValue.garnishes.remove(atOffsets: $0) }
      Button {
        let line = RecipeDraft.Line(unit: .none)
        manualDraft.wrappedValue.garnishes.append(line)
        focus = .garnish(line.id)
      } label: {
        Label("Add garnish", systemImage: "plus")
      }
    }
  }

  private var stepsSection: some View {
    Section("Method") {
      ForEach(Array(manualDraft.steps.enumerated()), id: \.element.id) { index, $step in
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.m) {
          Text("\(index + 1)")
            .textStyle(.quantity)
            .foregroundStyle(.accent)
            .frame(minWidth: 20, alignment: .leading)
          TextField("Step", text: $step.text, axis: .vertical)
            .focused($focus, equals: .step(step.id))
        }
        .reviewHighlight(draft.uncertain.contains(.steps))
      }
      .onMove { manualDraft.wrappedValue.steps.move(fromOffsets: $0, toOffset: $1) }
      .onDelete { manualDraft.wrappedValue.steps.remove(atOffsets: $0) }
      Button {
        let step = RecipeDraft.Step()
        manualDraft.wrappedValue.steps.append(step)
        focus = .step(step.id)
      } label: {
        Label("Add step", systemImage: "plus")
      }
    }
  }

  // MARK: Actions

  private var manualDraft: Binding<RecipeDraft> { parsing.editing($draft) }

  private func servingBinding<Value>(
    _ keyPath: WritableKeyPath<RecipeDraft, Value>, field: RecipeDraft.UncertainField
  ) -> Binding<Value> {
    Binding(
      get: { draft[keyPath: keyPath] },
      set: { value in
        if voice.allowsVoice { editedServing.insert(field) }
        manualDraft.wrappedValue[keyPath: keyPath] = value
      })
  }

  private func fillFromTranscript() {
    guard voice.allowsVoice, let transcript = voice.transcript else { return }
    parsing.start(transcript, using: transcriptParser ?? RecipeDraftParser()) { parsed in
      draft.applyVoice(parsed, keeping: editedServing)
    }
  }

  private func pickerText(for target: PickerTarget) -> String {
    guard case .line(let id) = target else { return "" }
    return draft.ingredients.first { $0.id == id }?.name ?? ""
  }

  private func pick(_ name: String, for target: PickerTarget) {
    switch target {
    case .line(let id):
      if let index = draft.ingredients.firstIndex(where: { $0.id == id }) {
        manualDraft.wrappedValue.ingredients[index].name = name
      }
    case .newIngredient:
      if let index = draft.ingredients.firstIndex(where: { $0.trimmedName.isEmpty }) {
        manualDraft.wrappedValue.ingredients[index].name = name
        focus = .quantity(draft.ingredients[index].id)
      } else {
        let line = RecipeDraft.Line(name: name)
        manualDraft.wrappedValue.ingredients.append(line)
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
  var startsAt: RecipeEditorView.StartSection?
  var transcript: String?

  init(
    _ draft: RecipeDraft, startsAt: RecipeEditorView.StartSection? = nil,
    transcript: String? = nil
  ) {
    self.draft = draft
    self.startsAt = startsAt
    self.transcript = transcript
  }

  var body: some View {
    RecipeEditorView(
      draft: populatedDraft, startsAt: startsAt,
      voice: RecipeVoiceSession(
        mode: draft.mode, preference: Preference(false), permissions: Permissions(),
        capture: Capture(), transcript: transcript),
      transcriptParser: RecipeDraftParser.heuristicOnly()
    )
    .environment(Fixtures.myLibrary)
  }

  static func voiceEntry() -> some View {
    FreeformRecipeView(
      parser: .heuristicOnly(), recipeID: "user.new",
      voice: RecipeVoiceSession(
        mode: .new, preference: Preference(true), permissions: Permissions(), capture: Capture())
    )
    .environment(Fixtures.myLibrary)
  }

  private var populatedDraft: RecipeDraft {
    var draft = draft
    if let transcript {
      draft.applyVoice(RecipeDraftParser.heuristicOnly().parseTranscriptWithoutModel(transcript))
    }
    return draft
  }

  private final class Preference: RecipeVoicePreference {
    var automaticallyOffersVoice: Bool
    init(_ offersVoice: Bool) { automaticallyOffersVoice = offersVoice }
  }

  private struct Permissions: RecipeVoicePermissions {
    let microphone: VoiceAuthorization = .granted
    let speech: VoiceAuthorization = .granted
    func requestMicrophone() async -> VoiceAuthorization { .granted }
    func requestSpeech() async -> VoiceAuthorization { .granted }
  }

  private final class Capture: RecipeVoiceCapture {
    private var receive: RecipeVoiceReceiver?
    func start(_ receive: @escaping RecipeVoiceReceiver) {
      self.receive = receive
      receive(.started)
      receive(.partial(Self.transcript))
    }
    func finish() { receive?(.finished(Self.transcript)) }
    func cancel() { receive = nil }

    static let transcript =
      "This is called Orange Negroni. Notes: Bright and bittersweet. "
      + "30 milliliters gin, 30 milliliters Campari, 30 milliliters sweet vermouth. "
      + "Stir with ice. Strain into a rocks glass over an ice cube. Garnish with an orange twist."
  }

  static var sampleTranscript: String { Capture.transcript }
}

extension View {
  /// Tints a form row that the free-text parser guessed, until the user edits it.
  func reviewHighlight(_ isOn: Bool) -> some View {
    listRowBackground(isOn ? Color.accent.opacity(0.2) : nil)
      .accessibilityHint(isOn ? Text("Filled in automatically; check it") : Text(""))
  }
}
