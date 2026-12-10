import RecipeKit
import SwiftUI

/// The "+" flow's first step: write, paste or dictate a recipe the way you'd scribble it, and
/// `RecipeDraftParser` fills in the editor for review. "Start from scratch" skips to a blank
/// editor. Without Apple Intelligence it says so and opens the editor with the text as the
/// description.
struct FreeformRecipeView: View {
  let parser: RecipeDraftParser
  let onSave: (Recipe) -> Void
  /// Fixed recipe ID for routes, so the procedural art is the same every run.
  var recipeID: RecipeID?

  @State private var text: String
  @State private var phase = Phase.writing
  @State private var problem: String?
  @State private var voice: RecipeVoiceSession?
  @FocusState private var focused: Bool
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var scenePhase

  enum Phase {
    case writing, reading
    case editing(RecipeDraft, RecipeVoiceSession? = nil)
  }

  init(
    parser: RecipeDraftParser, text: String = "", recipeID: RecipeID? = nil,
    voice: RecipeVoiceSession? = nil,
    onSave: @escaping (Recipe) -> Void = { _ in }
  ) {
    self.parser = parser
    self.recipeID = recipeID
    self.onSave = onSave
    _text = State(initialValue: text)
    _voice = State(initialValue: voice)
  }

  init(recipes: [Recipe], onSave: @escaping (Recipe) -> Void) {
    self.init(
      parser: RecipeDraftParser(recipes: recipes),
      voice: RecipeVoiceSession(
        mode: .new, preference: StoredRecipeVoicePreference(),
        permissions: DeviceRecipeVoicePermissions(), capture: DeviceRecipeVoiceCapture()),
      onSave: onSave)
  }

  var body: some View {
    if case .editing(let draft, let voice) = phase {
      RecipeEditorView(draft: draft, voice: voice, transcriptParser: parser, onSave: onSave)
    } else {
      NavigationStack {
        form
          .navigationTitle("New Recipe")
          .navigationBarTitleDisplayMode(.inline)
          .toolbar {
            ToolbarItem(placement: .cancellationAction) {
              Button("Cancel") { dismiss() }
            }
          }
      }
      .disabled(offersVoice)
      .accessibilityHidden(offersVoice)
      .overlay {
        if let voice, offersVoice { RecipeVoiceOverlay(voice: voice) }
      }
      .interactiveDismissDisabled(!trimmed.isEmpty || offersVoice)
      .onAppear { if !offersVoice { parser.prepare() } }
      .onChange(of: voice?.phase) { _, phase in
        if phase == .form, voice?.transcriptRevision == nil { parser.prepare() }
      }
      .onChange(of: voice?.transcriptRevision) {
        if let voice, voice.transcriptRevision != nil {
          phase = .editing(recipeID.map { RecipeDraft.new(id: $0) } ?? .new(), voice)
        }
      }
      .onDisappear { voice?.stop() }
      .onChange(of: scenePhase) { _, phase in
        if phase == .background { voice?.stop() }
      }
    }
  }

  private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
  private var offersVoice: Bool { voice.map { $0.phase != .form } ?? false }

  private var unavailableReason: String? {
    if case .unavailable(let reason) = parser.availability { reason } else { nil }
  }

  private var form: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        Text("Describe or paste a recipe")
          .textStyle(.title2)
          .accessibilityAddTraits(.isHeader)
        Text("Write it the way you'd scribble it, or tap the mic on the keyboard to dictate.")
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)

        ZStack(alignment: .topLeading) {
          if text.isEmpty {
            Text("2oz rye, ¾ sweet vermouth, couple dashes Angostura. Stir, coupe, cherry.")
              .foregroundStyle(.textTertiary)
              .padding(.horizontal, 5)
              .padding(.vertical, 8)
              .accessibilityHidden(true)
          }
          TextEditor(text: $text)
            .focused($focused)
            .scrollContentBackground(.hidden)
            .frame(minHeight: 180)
            .accessibilityLabel("Recipe text")
            .accessibilityIdentifier("freeform.text")
        }
        .textStyle(.body)
        .padding(Theme.Space.s)
        .background(Color.dsSurface, in: RoundedRectangle(cornerRadius: Theme.Radius.surface))
        .disabled(isReading)

        if text.isEmpty {
          PasteButton(payloadType: String.self) { strings in
            text = strings.joined(separator: "\n")
          }
          .buttonBorderShape(.capsule)
          .labelStyle(.titleAndIcon)
          if let voice {
            Button {
              focused = false
              voice.offerAgain()
            } label: {
              Label("Read recipe aloud", systemImage: "mic")
            }
            .accessibilityIdentifier("editor.voice.offer")
          }
        }

        if let unavailableReason {
          Label {
            Text(
              "\(unavailableReason) The recipe can't be filled in automatically; your text "
                + "goes into the description so you can finish it by hand.")
          } icon: {
            Image(systemName: "exclamationmark.bubble")
          }
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          .accessibilityIdentifier("freeform.unavailable")
        }
        if let problem {
          Label(problem, systemImage: "questionmark.bubble")
            .textStyle(.meta)
            .foregroundStyle(.textSecondary)
        }

        Button(action: fill) {
          if isReading {
            HStack(spacing: Theme.Space.s) {
              ProgressView()
              Text("Reading your recipe…")
            }
            .frame(maxWidth: .infinity)
          } else {
            Label(
              unavailableReason == nil ? "Fill In Recipe" : "Continue",
              systemImage: unavailableReason == nil ? "sparkles" : "arrow.right"
            )
            .frame(maxWidth: .infinity)
          }
        }
        .buttonStyle(.primaryAction)
        .disabled(trimmed.isEmpty || isReading)
        .accessibilityIdentifier("freeform.fill")
        .screenshotPending(isReading)

        Button("Start from scratch") {
          phase = .editing(recipeID.map { RecipeDraft.new(id: $0) } ?? .new())
        }
        .buttonStyle(.textAction)
        .frame(maxWidth: .infinity)
        .disabled(isReading)
        .accessibilityIdentifier("freeform.scratch")
      }
      .padding(Theme.Space.gutter)
    }
    .scrollDismissesKeyboard(.interactively)
    .background(Color.dsBackground)
  }

  private var isReading: Bool { if case .reading = phase { true } else { false } }

  private func fill() {
    let text = trimmed
    let id = recipeID ?? UserRecipes.newID()
    focused = false
    problem = nil
    if unavailableReason == nil { phase = .reading }
    Task {
      do {
        phase = .editing(try await RecipeDraft.filling(text, with: parser, id: id))
      } catch {
        problem = "Couldn't find any ingredients in that. Try listing them with their amounts."
        phase = .writing
      }
    }
  }
}

extension RecipeDraft {
  /// Free text → a draft for the editor: what "Fill In Recipe" and Siri's "Add a cocktail" do.
  ///
  /// Without Apple Intelligence the text goes in the description (with a notice); if the model
  /// fails, the plain reader fills in what it can. Throws `nothingFound` only when the model ran
  /// and found no recipe; pass `fallbackWhenNothingFound` to get the text-in-description draft
  /// instead (Siri can't send you back to rewrite it).
  @MainActor
  static func filling(
    _ text: String, with parser: RecipeDraftParser, id: RecipeID = UserRecipes.newID(),
    fallbackWhenNothingFound: Bool = false
  ) async throws -> RecipeDraft {
    if case .unavailable(let reason) = parser.availability {
      return .freeformFallback(
        text: text, reason: "\(reason) Your text is in the description.", id: id)
    }
    do {
      return RecipeDraft(parsed: try await parser.parse(text), id: id)
    } catch RecipeDraftParser.ParseError.nothingFound {
      guard fallbackWhenNothingFound else { throw RecipeDraftParser.ParseError.nothingFound }
      return .freeformFallback(
        text: text, reason: "Couldn't find a recipe in that, so it's in the description.", id: id)
    } catch {
      // The model failed (guardrails, context size): fill in what the plain reader can.
      let rough = parser.parseWithoutModel(text)
      var draft =
        rough.ingredients.isEmpty
        ? RecipeDraft.freeformFallback(text: text, id: id) : RecipeDraft(parsed: rough, id: id)
      draft.notice =
        "Apple Intelligence couldn't read this, so it was filled in roughly. Check every field."
      return draft
    }
  }
}

/// The free-text step for `Routes`: the heuristic reader stands in for the model, so "Fill In
/// Recipe" works the same on every simulator.
struct FreeformRoute: View {
  var text = ""
  var unavailable = false

  static let sample = """
    Manhattan
    2oz rye, 3/4 sweet vermouth, couple dashes angostura, a barspoon of cherry syrup
    stir, coupe, cherry
    my dad swaps in bourbon when he's out of rye
    """

  static let unavailableReason = "This iPhone doesn't support Apple Intelligence."

  /// `editor/freeform/parsed`: the sample read into the editor, guesses highlighted.
  static func parsedDraft() -> RecipeDraft {
    RecipeDraft(
      parsed: RecipeDraftParser.heuristicOnly().parseWithoutModel(sample), id: "user.freeform")
  }

  /// `editor/freeform/fallback`: no model, the text in the description.
  static func fallbackDraft() -> RecipeDraft {
    .freeformFallback(
      text: sample, reason: "\(unavailableReason) Your text is in the description.",
      id: "user.freeform")
  }

  var body: some View {
    FreeformRecipeView(
      parser: .heuristicOnly(unavailableReason: unavailable ? Self.unavailableReason : nil),
      text: text, recipeID: "user.freeform"
    )
    .environment(Fixtures.myLibrary)
  }
}
