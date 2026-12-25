import Foundation
import RecipeKit

extension RecipeDraft {
  /// Parts of the form a fill left alone because the user had already filled them in.
  enum KeptPart: String, CaseIterable {
    case name, method, glass, ice, ingredients, garnish, steps

    /// How the notice names it, lowercase mid-sentence.
    var title: String {
      switch self {
      case .name:
        String(localized: "name", comment: "Editor notice: a part of the form kept as typed")
      case .method:
        String(localized: "method", comment: "Editor notice: a part of the form kept as typed")
      case .glass:
        String(localized: "glass", comment: "Editor notice: a part of the form kept as typed")
      case .ice:
        String(localized: "ice", comment: "Editor notice: a part of the form kept as typed")
      case .ingredients:
        String(localized: "ingredients", comment: "Editor notice: a part of the form kept as typed")
      case .garnish:
        String(localized: "garnish", comment: "Editor notice: a part of the form kept as typed")
      case .steps:
        String(localized: "steps", comment: "Editor notice: a part of the form kept as typed")
      }
    }
  }

  /// Fills the empty parts of a new recipe from free text (the editor's "describe it" sheet),
  /// never overwriting what the user typed or picked. `serving`: the method, glass and ice they
  /// chose, kept even when it's the default. Text the parser couldn't place goes in the pending
  /// note. Says in `notice` which parts it kept when the text had something else for them.
  /// Strings and row counts are capped, whatever the parser returns.
  ///
  /// - Returns: the parts it kept.
  @discardableResult
  mutating func fill(fromText parsed: ParsedRecipe, keeping serving: Set<UncertainField> = [])
    -> Set<KeptPart>
  {
    guard mode == .new else { return [] }
    var kept: Set<KeptPart> = []
    let parsedName = capped(parsed.name, limit: 120)
    if trimmedName.isEmpty {
      if !parsed.uncertain.contains(.name) { name = parsedName }
    } else if !parsedName.isEmpty, !parsed.uncertain.contains(.name),
      parsedName.localizedCaseInsensitiveCompare(trimmedName) != .orderedSame
    {
      kept.insert(.name)
    }
    let notes = capped(parsed.notes.joined(separator: "\n"), limit: 600)
    if !notes.isEmpty {
      pendingNote = [pendingNote, notes].compactMap { $0 }.joined(separator: "\n")
    }

    /// Method, glass and ice: filled while still the default and not picked by hand.
    func serve<Value: Equatable>(
      _ keyPath: WritableKeyPath<RecipeDraft, Value>, _ value: Value, default original: Value,
      _ field: UncertainField, _ part: KeptPart, parsedField: ParsedRecipe.Field
    ) {
      guard !parsed.uncertain.contains(parsedField), self[keyPath: keyPath] != value else { return }
      if !serving.contains(field), self[keyPath: keyPath] == original {
        self[keyPath: keyPath] = value
      } else {
        kept.insert(part)
      }
    }
    serve(
      \.technique, parsed.technique, default: base.technique, .technique, .method,
      parsedField: .technique)
    serve(\.glass, parsed.glass, default: base.glass, .glass, .glass, parsedField: .glass)
    serve(\.ice, parsed.ice, default: base.ice, .ice, .ice, parsedField: .ice)

    if !parsed.ingredients.isEmpty {
      if ingredients.allSatisfy(isUntouched) {
        ingredients = filledLines(parsed.ingredients.prefix(24), garnish: false, parsed: parsed)
      } else {
        kept.insert(.ingredients)
      }
    }
    if !parsed.garnishes.isEmpty {
      if garnishes.allSatisfy({ $0.trimmedName.isEmpty }) {
        garnishes = filledLines(parsed.garnishes.prefix(8), garnish: true, parsed: parsed)
      } else {
        kept.insert(.garnish)
      }
    }
    if !parsed.steps.isEmpty, !parsed.uncertain.contains(.steps) {
      if steps.allSatisfy({ $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
        steps = parsed.steps.prefix(24).map { Step(text: capped($0, limit: 400)) }
        tagsIngredientsInSteps = true
      } else {
        kept.insert(.steps)
      }
    }
    // Comma-separated, no "and": a list of form parts, not a sentence.
    let parts = KeptPart.allCases.filter(kept.contains).map(\.title).joined(separator: ", ")
    notice =
      kept.isEmpty
      ? nil
      : String(
        localized: "Kept what you'd already filled in: \(parts). The rest is from your text.",
        comment: "Editor notice; the placeholder lists form parts, e.g. \"name, glass, ice\"")
    return kept
  }

  private func capped(_ text: String, limit: Int) -> String {
    String(text.unicodeScalars.prefix(limit)).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private mutating func filledLines(
    _ lines: ArraySlice<ParsedIngredient>, garnish: Bool, parsed: ParsedRecipe
  ) -> [Line] {
    lines.enumerated().map { index, ingredient in
      var line = Line(ingredient.recipeIngredient(isGarnish: garnish))
      line.name = capped(line.name, limit: 120)
      line.note = line.note.map { capped($0, limit: 120) }
      if parsed.uncertain.contains(garnish ? .garnish(index) : .ingredient(index)) {
        uncertain.insert(.line(line.id))
      }
      return line
    }
  }
}
