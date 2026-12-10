import RecipeKit
import SwiftUI

/// The editor's quiet "describe it" control: type, paste or dictate (the keyboard's mic) a recipe
/// the way you'd scribble it, and `RecipeDraftParser` reads it into the form behind. It fills the editor, it
/// doesn't replace it: fields you already filled in stay as they are (`RecipeDraft.fill`).
struct DescribeRecipeSheet: View {
  let parser: RecipeDraftParser
  /// The read recipe, handed to the editor; the sheet closes after.
  let onRead: (ParsedRecipe) -> Void

  @State private var text: String
  @State private var reading: Task<Void, Never>?
  @State private var problem: String?
  @FocusState private var focused: Bool
  @Environment(\.dismiss) private var dismiss

  init(parser: RecipeDraftParser, text: String = "", onRead: @escaping (ParsedRecipe) -> Void) {
    self.parser = parser
    self.onRead = onRead
    _text = State(initialValue: text)
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
          Text(
            "Write it the way you'd scribble it, or tap the mic on the keyboard to dictate. "
              + "It fills the fields you haven't."
          )
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          field
          if text.isEmpty {
            PasteButton(payloadType: String.self) { strings in
              text = strings.joined(separator: "\n")
            }
            .buttonBorderShape(.capsule)
            .labelStyle(.titleAndIcon)
          }
          if let problem {
            Label(problem, systemImage: "questionmark.bubble")
              .textStyle(.meta)
              .foregroundStyle(.textSecondary)
              .accessibilityIdentifier("describe.problem")
          }
          if isReading {
            HStack(spacing: Theme.Space.s) {
              ProgressView()
              Text("Reading your recipe…")
            }
            .textStyle(.meta)
            .foregroundStyle(.textSecondary)
          }
        }
        .padding(Theme.Space.gutter)
      }
      .scrollDismissesKeyboard(.interactively)
      .background(Color.dsBackground)
      .navigationTitle("Describe It")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") {
            reading?.cancel()
            dismiss()
          }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Fill In", action: read)
            .disabled(trimmed.isEmpty || isReading)
            .accessibilityIdentifier("describe.fill")
        }
      }
    }
    .interactiveDismissDisabled(!trimmed.isEmpty)
    .screenshotPending(isReading)
    .onAppear {
      parser.prepare()
      focused = true
    }
    .onDisappear { reading?.cancel() }
  }

  private var field: some View {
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
        .frame(minHeight: 160)
        .accessibilityLabel("Recipe text")
        .accessibilityIdentifier("describe.text")
    }
    .textStyle(.body)
    .padding(Theme.Space.s)
    .background(Color.dsSurface, in: RoundedRectangle(cornerRadius: Theme.Radius.surface))
    .disabled(isReading)
  }

  private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
  private var isReading: Bool { reading != nil }

  private func read() {
    let text = trimmed
    focused = false
    problem = nil
    reading = Task {
      defer { reading = nil }
      do {
        let parsed = try await parser.readForEditor(text)
        guard !Task.isCancelled else { return }
        onRead(parsed)
        dismiss()
      } catch {
        guard !Task.isCancelled else { return }
        problem = "Couldn't find any ingredients in that. Try listing them with their amounts."
      }
    }
  }
}

extension RecipeDraftParser {
  /// Free text for the editor's "describe it" sheet. Uses the model when it can and falls back to
  /// the plain reader when it can't (no Apple Intelligence, guardrails): the form is there to
  /// check and finish it, so a rough read beats none. Throws `nothingFound` when neither finds an
  /// ingredient.
  func readForEditor(_ text: String) async throws -> ParsedRecipe {
    let parsed: ParsedRecipe
    do {
      parsed = try await parse(text)
    } catch ParseError.nothingFound {
      throw ParseError.nothingFound
    } catch {
      parsed = parseWithoutModel(text)
    }
    guard !parsed.ingredients.isEmpty else { throw ParseError.nothingFound }
    return parsed
  }
}
