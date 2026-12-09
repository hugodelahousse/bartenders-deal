import Foundation
import RecipeKit

@MainActor
protocol RecipeTranscriptParser {
  func parseTranscript(_ transcript: String) async -> ParsedRecipe?
}

enum RecipeVoiceDraft {
  static func text(_ text: String, limit: Int) -> String {
    String(text.unicodeScalars.prefix(limit)).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  static func inputs(_ transcript: String) -> (recipe: String, notes: [String]) {
    let transcript = text(transcript, limit: 4_000)
    let pattern = #"(?i)(?:^|[.!?;\n]\s*|\s+)(?:notes?|description)\s*:\s*([^.!?;\n]+)[.!?;]?"#
    let regex = try? NSRegularExpression(pattern: pattern)
    let notes =
      regex?.matches(in: transcript, range: NSRange(transcript.startIndex..., in: transcript))
      .compactMap { Range($0.range(at: 1), in: transcript).map { String(transcript[$0]) } } ?? []
    let recipe = transcript.replacingOccurrences(
      of: pattern, with: ". ", options: .regularExpression
    )
    .replacingOccurrences(
      of: #"(?i)^(?:this is called|it is called|name:)\s+"#, with: "",
      options: .regularExpression)
    return (recipe.trimmingCharacters(in: CharacterSet(charactersIn: ". \n")), notes)
  }

  static func bounded(_ sketch: RecipeSketch) -> RecipeSketch {
    var sketch = sketch
    sketch.name = sketch.name.map { text($0, limit: 120) }
    sketch.ingredients = sketch.ingredients.prefix(24).map {
      .init(text: text($0.text, limit: 400), nameHint: $0.nameHint.map { text($0, limit: 120) })
    }
    sketch.garnishes = sketch.garnishes.prefix(8).map { text($0, limit: 120) }
    sketch.steps = sketch.steps.prefix(24).map { text($0, limit: 400) }
    sketch.notes = []
    return sketch
  }
}

extension RecipeDraft {
  mutating func applyVoice(_ parsed: ParsedRecipe, keeping serving: Set<UncertainField> = []) {
    guard mode == .new else { return }
    if trimmedName.isEmpty, !parsed.uncertain.contains(.name) {
      name = RecipeVoiceDraft.text(parsed.name, limit: 120)
    }
    if summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      summary = RecipeVoiceDraft.text(parsed.notes.joined(separator: " "), limit: 600)
    }
    if !serving.contains(.technique), technique == base.technique,
      !parsed.uncertain.contains(.technique)
    {
      technique = parsed.technique
    }
    if !serving.contains(.glass), glass == base.glass, !parsed.uncertain.contains(.glass) {
      glass = parsed.glass
    }
    if !serving.contains(.ice), ice == base.ice, !parsed.uncertain.contains(.ice) {
      ice = parsed.ice
    }

    if !parsed.ingredients.isEmpty,
      ingredients.allSatisfy({
        $0.trimmedName.isEmpty
          && $0.quantity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
          && $0.unit == .measure(.ml) && $0.note == nil && !$0.isOptional
      })
    {
      ingredients = voiceLines(parsed.ingredients.prefix(24), garnish: false, parsed: parsed)
    }
    if !parsed.garnishes.isEmpty, garnishes.allSatisfy({ $0.trimmedName.isEmpty }) {
      garnishes = voiceLines(parsed.garnishes.prefix(8), garnish: true, parsed: parsed)
    }
    if !parsed.steps.isEmpty, !parsed.uncertain.contains(.steps),
      steps.allSatisfy({ $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    {
      steps = parsed.steps.prefix(24).map { Step(text: RecipeVoiceDraft.text($0, limit: 400)) }
    }
  }

  private mutating func voiceLines(
    _ lines: ArraySlice<ParsedIngredient>, garnish: Bool, parsed: ParsedRecipe
  ) -> [Line] {
    lines.enumerated().map { index, ingredient in
      var line = Line(ingredient.recipeIngredient(isGarnish: garnish))
      line.name = RecipeVoiceDraft.text(line.name, limit: 120)
      line.note = line.note.map { RecipeVoiceDraft.text($0, limit: 120) }
      if parsed.uncertain.contains(garnish ? .garnish(index) : .ingredient(index)) {
        uncertain.insert(.line(line.id))
      }
      return line
    }
  }
}
