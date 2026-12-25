import SwiftUI

/// The editor's quiet "describe it" control: type, paste or dictate (the keyboard's mic) a recipe
/// the way you'd scribble it, and `RecipeDraftParser` reads it into the form behind. It fills the editor, it
/// doesn't replace it: fields you already filled in stay as they are (`RecipeDraft.fill`).
///
/// A link instead of text is opened and read from the page (`RecipeURLImporter`).
struct DescribeRecipeSheet: View {
  let parser: RecipeDraftParser
  let importer: RecipeURLImporter
  /// The read recipe, handed to the editor; the sheet closes after.
  let onRead: (Result) -> Void

  enum Result {
    case text(ParsedRecipe)
    case page(RecipeURLImporter.Imported)
  }

  @State private var text: String
  @State private var reading: Task<Void, Never>?
  @State private var problem: String?
  @FocusState private var focused: Bool
  @Environment(\.dismiss) private var dismiss

  init(
    parser: RecipeDraftParser, importer: RecipeURLImporter,
    start: RecipeEditorView.DescribeStart = .init(), onRead: @escaping (Result) -> Void
  ) {
    self.parser = parser
    self.importer = importer
    self.onRead = onRead
    _text = State(initialValue: start.text)
    _problem = State(initialValue: start.problem)
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
          Text(
            """
            Write it the way you'd scribble it, dictate it, or paste a link to a recipe. \
            It fills the fields you haven't.
            """
          )
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          field
          if text.isEmpty {
            // Some apps copy a link as a URL only, with no text beside it.
            PasteButton(supportedContentTypes: [.url, .plainText], payloadAction: paste)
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
              Text(
                link.map {
                  String(
                    localized: "Reading \(RecipeURLImporter.displayHost($0))…",
                    comment: "Status while importing a recipe page; the placeholder is the site")
                } ?? String(localized: "Reading your recipe…"))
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
          Button(
            link == nil
              ? String(localized: "Fill In", comment: "Describe It sheet: fill the form from text")
              : String(localized: "Import", comment: "Describe It sheet: import a pasted link"),
            action: read
          )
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

  /// Set when the text is only a link.
  private var link: URL? { RecipeURLImporter.link(in: text) }

  /// A pasted link is read right away; pasted text waits for Fill In, to be checked first.
  private func paste(_ providers: [NSItemProvider]) {
    Task {
      var parts: [String] = []
      for provider in providers {
        if let part = await Self.string(from: provider) { parts.append(part) }
      }
      guard !parts.isEmpty else { return }
      text = parts.joined(separator: "\n")
      if link != nil { read() }
    }
  }

  private static func string(from provider: NSItemProvider) async -> String? {
    if provider.canLoadObject(ofClass: String.self) {
      return await withCheckedContinuation { done in
        _ = provider.loadObject(ofClass: String.self) { text, _ in done.resume(returning: text) }
      }
    }
    guard provider.canLoadObject(ofClass: URL.self) else { return nil }
    return await withCheckedContinuation { done in
      _ = provider.loadObject(ofClass: URL.self) { url, _ in
        done.resume(returning: url?.absoluteString)
      }
    }
  }

  private func read() {
    let text = trimmed
    let link = link
    focused = false
    problem = nil
    reading = Task {
      defer { reading = nil }
      do {
        let result: Result =
          if let link {
            .page(try await importer.importRecipe(from: link))
          } else {
            .text(try await parser.readForEditor(text))
          }
        guard !Task.isCancelled else { return }
        onRead(result)
        dismiss()
      } catch let error as RecipeURLImporter.ImportError {
        guard !Task.isCancelled else { return }
        problem = error.errorDescription
      } catch {
        guard !Task.isCancelled else { return }
        problem = String(
          localized: "Couldn't find any ingredients in that. Try listing them with their amounts.")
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
