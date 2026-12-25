import RecipeKit
import SwiftUI

extension RecipeDraft {
  /// Free text → a draft for the editor: what Siri's "Add a cocktail" does: it opens
  /// the editor with it.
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
        text: text,
        reason: String(
          localized: "\(reason) Your text is in the description.",
          comment: "Editor notice; the placeholder is why Apple Intelligence can't run"),
        id: id)
    }
    do {
      return RecipeDraft(parsed: try await parser.parse(text), id: id)
    } catch RecipeDraftParser.ParseError.nothingFound {
      guard fallbackWhenNothingFound else { throw RecipeDraftParser.ParseError.nothingFound }
      return .freeformFallback(
        text: text,
        reason: String(localized: "Couldn't find a recipe in that, so it's in the description."),
        id: id)
    } catch {
      // The model failed (guardrails, context size): fill in what the plain reader can.
      let rough = parser.parseWithoutModel(text)
      var draft =
        rough.ingredients.isEmpty
        ? RecipeDraft.freeformFallback(text: text, id: id) : RecipeDraft(parsed: rough, id: id)
      draft.notice = String(
        localized:
          "Apple Intelligence couldn't read this, so it was filled in roughly. Check every field.")
      return draft
    }
  }
}

#if DEBUG || AUTOMATION
/// Free-text drafts for `Routes`: the heuristic reader stands in for the model, so they're the
/// same on every simulator.
@MainActor enum FreeformRoute {
  static let sample = """
    Manhattan
    2oz rye, 3/4 sweet vermouth, couple dashes angostura, a barspoon of cherry syrup
    stir, coupe, cherry
    my dad swaps in bourbon when he's out of rye
    """

  static let unavailableReason = "This device doesn't support Apple Intelligence."

  /// `editor/freeform/parsed`: the sample read into the editor, guesses highlighted.
  static func parsedDraft() -> RecipeDraft {
    RecipeDraft(
      parsed: RecipeDraftParser.heuristicOnly().parseWithoutModel(sample), id: "user.freeform")
  }

  /// `editor/freeform/fallback`: Siri without the model, the text in the description.
  static func fallbackDraft() -> RecipeDraft {
    .freeformFallback(
      text: sample, reason: "\(unavailableReason) Your text is in the description.",
      id: "user.freeform")
  }

  /// `editor/describe/kept`: the name and glass set by hand, then the sample filled in.
  static func keptDraft() -> RecipeDraft {
    var draft = RecipeDraft.new(id: "user.new")
    draft.name = "Dad's Manhattan"
    draft.glass = .rocks
    draft.fill(
      fromText: RecipeDraftParser.heuristicOnly().parseWithoutModel(sample), keeping: [.glass])
    return draft
  }
}
#endif
