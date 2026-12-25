import CatalogKit
import Foundation
import FoundationModels
import RecipeKit

/// Reads a recipe written the way you'd scribble it ("2oz rye, 3/4 sweet vermouth, couple dashes
/// angostura, stir, coupe, cherry") into a structured `ParsedRecipe`, on device.
///
/// The on-device model (Foundation Models, like Browse's sentence search) only splits the text
/// into parts: ingredient lines as written, garnishes, steps, and the method/glass/ice if stated.
/// Everything else is deterministic (`RecipeAssembler`): amounts and fractions, units, matching
/// names to the catalog, preferring what the text says outright over the model, and marking every
/// guess in `ParsedRecipe.uncertain`. Show the result for review; never save it unseen.
///
/// Used by the editor's "Describe it" (`readForEditor`) and by Siri (#106):
///
///     let parser = RecipeDraftParser()
///     guard parser.availability == .available else { … }
///     let parsed = try await parser.parse(text)
///     let recipe = parsed.recipe()   // or RecipeDraft(parsed:) for the editor
@MainActor
public final class RecipeDraftParser {
  public enum Availability: Equatable, Sendable {
    case available
    /// Why the model can't run, in words for the user.
    case unavailable(String)
  }

  public enum ParseError: Error, LocalizedError, Equatable {
    case unavailable(String)
    /// The text has nothing that reads as a recipe.
    case nothingFound

    public var errorDescription: String? {
      switch self {
      case .unavailable(let reason): reason
      case .nothingFound: String(localized: "Couldn't find a recipe in that text.")
      }
    }
  }

  let assembler: RecipeAssembler
  /// `false` for `heuristicOnly()`: parses never call the model.
  let usesModel: Bool
  private let model = SystemLanguageModel.default
  private var nextSession: LanguageModelSession?

  /// - Parameters:
  ///   - catalog: known ingredients names are matched to; the bundled catalog by default, in
  ///     English, the names recipes store (French names still match: `IngredientMatcher`).
  ///   - knownIngredientNames: more names to match, e.g. the library's ingredient lines.
  ///   - volumeUnit: `.ml` or `.oz`; volumes are converted to it.
  public init(
    catalog: Catalog? = try? Catalog.bundled(translated: false),
    knownIngredientNames: [String] = [],
    volumeUnit: MeasureUnit = .ml
  ) {
    assembler = RecipeAssembler(
      matcher: IngredientMatcher(catalog: catalog, extraNames: knownIngredientNames),
      volumeUnit: volumeUnit)
    usesModel = true
  }

  /// Matches names against the catalog and every ingredient line in the library; volumes in the
  /// unit the user pours in, like the editor's new lines.
  convenience init(recipes: [Recipe], volumeUnit: VolumeUnit = .preferred) {
    let names = Set(recipes.flatMap { $0.ingredients.map(\.name) })
    self.init(knownIngredientNames: names.sorted(), volumeUnit: volumeUnit.measureUnit)
  }

  #if DEBUG || AUTOMATION
  /// A parser that never calls the model: `parse(_:)` uses the heuristic reader. For routes,
  /// previews and tests.
  static func heuristicOnly(
    catalog: Catalog? = Fixtures.catalog, volumeUnit: MeasureUnit = .ml,
    unavailableReason: String? = nil
  ) -> RecipeDraftParser {
    let parser = RecipeDraftParser(catalog: catalog, volumeUnit: volumeUnit, usesModel: false)
    parser.forcedUnavailableReason = unavailableReason
    return parser
  }
  #endif

  /// Routes: show the "no Apple Intelligence" state.
  private var forcedUnavailableReason: String?

  private init(catalog: Catalog?, volumeUnit: MeasureUnit, usesModel: Bool) {
    assembler = RecipeAssembler(
      matcher: IngredientMatcher(catalog: catalog), volumeUnit: volumeUnit)
    self.usesModel = usesModel
  }

  public var availability: Availability {
    if let forcedUnavailableReason { return .unavailable(forcedUnavailableReason) }
    guard usesModel else { return .available }
    switch model.availability {
    case .available:
      return model.supportsLocale()
        ? .available
        : .unavailable(String(localized: "Apple Intelligence doesn't support your language yet."))
    case .unavailable(.deviceNotEligible):
      return .unavailable(String(localized: "This device doesn't support Apple Intelligence."))
    case .unavailable(.appleIntelligenceNotEnabled):
      return .unavailable(String(localized: "Apple Intelligence is turned off in Settings."))
    case .unavailable(.modelNotReady):
      return .unavailable(
        String(
          localized: "Apple Intelligence is still getting ready. Try again in a little while."))
    case .unavailable:
      return .unavailable(String(localized: "Apple Intelligence isn't available right now."))
    }
  }

  /// Warms the model up when a parse is likely to follow (the free-text box appeared).
  public func prepare() {
    guard usesModel, availability == .available, nextSession == nil else { return }
    let session = LanguageModelSession(model: model, instructions: Self.instructions)
    session.prewarm()
    nextSession = session
  }

  /// Parses `text` into a recipe for review.
  /// - Throws: `ParseError.unavailable` when the model can't run (check `availability` first),
  ///   `ParseError.nothingFound` for text with no ingredients, or the model's own error.
  public func parse(_ text: String) async throws -> ParsedRecipe {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { throw ParseError.nothingFound }
    let sketch: RecipeSketch
    if usesModel {
      if case .unavailable(let reason) = availability { throw ParseError.unavailable(reason) }
      sketch = try await generate(text).sketch
      // Given little or nothing to read, the model answers with a classic of its own.
      guard sketch.isGrounded(in: text) else { throw ParseError.nothingFound }
    } else {
      sketch = RecipeSketch.heuristic(text, matcher: assembler.matcher)
    }
    let parsed = assembler.assemble(sketch, source: text)
    guard !parsed.ingredients.isEmpty else { throw ParseError.nothingFound }
    return parsed
  }

  /// The deterministic reader alone, no model: good for terse lists, weak on prose.
  public func parseWithoutModel(_ text: String) -> ParsedRecipe {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return assembler.assemble(
      RecipeSketch.heuristic(text, matcher: assembler.matcher), source: text)
  }

  /// The model's raw output for `text`.
  func generate(_ text: String) async throws -> FreeformRecipe {
    let session =
      nextSession ?? LanguageModelSession(model: model, instructions: Self.instructions)
    nextSession = nil
    let response = try await session.respond(
      to: text, generating: FreeformRecipe.self,
      options: GenerationOptions(samplingMode: .greedy))
    return response.content
  }

  static let instructions = """
    You read a cocktail recipe written informally (a note, a pasted web page, dictation) and \
    split it into its parts. Copy ingredient lines exactly as written, amount included; never \
    convert or invent amounts. Leave out anything the text doesn't say.

    The text may be in French. Copy its lines and steps in French as written, but always give \
    each ingredient's usual English name.

    Example: "Manhattan. 2oz rye, 3/4 sweet vermouth, couple dashes angostura, stir, coupe, cherry"
    → name "Manhattan"; ingredients "2oz rye" (rye whiskey), "3/4 sweet vermouth" \
    (sweet vermouth), "couple dashes angostura" (Angostura bitters); garnishes "cherry"; \
    technique stir; glass cocktail; ice unstated; steps none.

    Example: "Mojito : 6 feuilles de menthe, 4,5 cl de rhum blanc, 2,5 cl de jus de citron vert, \
    2 cuillères de bar de sucre, compléter à l'eau gazeuse. Piler la menthe avec le sucre, \
    servir sur glace pilée, décorer d'un brin de menthe"
    → name "Mojito"; ingredients "6 feuilles de menthe" (mint), "4,5 cl de rhum blanc" \
    (white rum), "2,5 cl de jus de citron vert" (lime juice), "2 cuillères de bar de sucre" \
    (sugar), "compléter à l'eau gazeuse" (soda water); garnishes "brin de menthe"; \
    technique muddle; glass unstated; ice crushed; steps "Piler la menthe avec le sucre.", \
    "Servir sur glace pilée."
    """
}

/// The model's output: the recipe's parts, each copied from the text.
@Generable
struct FreeformRecipe {
  @Guide(description: "The drink's name as written in the text, or empty if it has none")
  var name: String

  @Guide(description: "Every ingredient that goes into the drink, in order", .maximumCount(16))
  var ingredients: [IngredientLine]

  @Guide(description: "Garnishes as written, e.g. \"cherry\", \"orange twist\"", .maximumCount(4))
  var garnishes: [String]

  @Guide(
    description:
      "The preparation steps the text gives, as short imperative sentences in the text's language; empty if it gives none",
    .maximumCount(8))
  var steps: [String]

  var technique: TechniqueChoice
  var glass: GlassChoice
  var ice: IceChoice

  @Generable
  struct IngredientLine {
    @Guide(description: "The ingredient line copied exactly from the text, with its amount")
    var text: String
    @Guide(description: "The ingredient's usual English name, e.g. \"rye whiskey\", \"lime juice\"")
    var ingredient: String
  }

  @Generable
  enum TechniqueChoice {
    case unstated, shake, stir, build, blend, swizzle, muddle
  }

  @Generable
  enum GlassChoice {
    case unstated, cocktail, rocks, doubleRocks, highball, flute, wine, goblet, hurricane, copo
    case tiki, julepCup, copperMug, irishCoffee, clayCup
  }

  @Generable
  enum IceChoice {
    case unstated, none, cubes, crushed, cracked, pebble
  }

  var sketch: RecipeSketch {
    RecipeSketch(
      name: name.isEmpty ? nil : name,
      ingredients: ingredients.map { .init(text: $0.text, nameHint: $0.ingredient) },
      garnishes: garnishes, steps: steps,
      technique: Technique(rawValue: "\(technique)"),
      glass: Glass(rawValue: "\(glass)"),
      ice: ice == .unstated ? nil : Ice(rawValue: "\(ice)"))
  }
}
