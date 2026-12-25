import Foundation
import FoundationModels
import RecipeKit

/// Turns a sentence search into filters. Browse talks to this protocol only, so tests and routes
/// use a stub and never touch the model.
@MainActor
protocol SearchInterpreter: AnyObject {
  /// False when the model can't run (device not eligible, Apple Intelligence off, model not
  /// downloaded yet). Browse then uses the keyword search, silently.
  var isAvailable: Bool { get }
  /// Called when a sentence is likely to follow, so the first answer comes faster.
  func prepare()
  /// `nil` if the sentence couldn't be interpreted.
  func interpret(_ text: String, vocabulary: IngredientVocabulary) async throws
    -> SearchInterpretation?
}

/// No model: Browse behaves as plain keyword search. The default for routes and previews.
@MainActor
final class NoSearchInterpreter: SearchInterpreter {
  var isAvailable: Bool { false }
  func prepare() {}
  func interpret(_ text: String, vocabulary: IngredientVocabulary) async throws
    -> SearchInterpretation?
  { nil }
}

/// Apple's on-device model via the Foundation Models framework. Nothing leaves the device.
@MainActor
final class OnDeviceSearchInterpreter: SearchInterpreter {
  private let model = SystemLanguageModel.default
  /// A fresh, prewarmed session for the next request; each request gets its own transcript.
  private var nextSession: LanguageModelSession?

  var isAvailable: Bool { model.availability == .available && model.supportsLocale() }

  func prepare() {
    guard isAvailable, nextSession == nil else { return }
    let session = Self.makeSession(model: model)
    session.prewarm()
    nextSession = session
  }

  func interpret(_ text: String, vocabulary: IngredientVocabulary) async throws
    -> SearchInterpretation?
  {
    guard isAvailable else { return nil }
    return try await generate(text).interpretation(request: text, vocabulary: vocabulary)
  }

  /// The model's raw output for `text`.
  func generate(_ text: String) async throws -> CocktailSearchFilter {
    let session = nextSession ?? Self.makeSession(model: model)
    nextSession = nil
    defer { prepare() }
    let response = try await session.respond(
      to: text, generating: CocktailSearchFilter.self,
      options: GenerationOptions(samplingMode: .greedy))
    return response.content
  }

  private static func makeSession(model: SystemLanguageModel) -> LanguageModelSession {
    LanguageModelSession(model: model, instructions: instructions)
  }

  static let instructions = """
    You read a request for a cocktail and list the search criteria it states. \
    Only list what the request says in so many words; most requests state one to three criteria. \
    Each criterion quotes the words it comes from.

    Kinds: spirit (base spirit), flavor, avoidFlavor (a flavor the drink must not have), \
    ingredient, avoidIngredient, technique (shake, stir, build, blend, swizzle, muddle), \
    strength (light, medium, strong), glass.

    Examples:
    "something bitter and stirred with gin" → spirit gin "gin"; flavor bitter "bitter"; \
    technique stir "stirred"
    "what can I make with rum and lime that isn't too sweet?" → spirit rum "rum"; \
    ingredient lime "lime"; avoidFlavor sweet "isn't too sweet"
    "strong whiskey drink, no egg" → spirit whiskey "whiskey"; strength strong "strong"; \
    avoidIngredient egg "no egg"

    Requests may be in French. Quote the French words, but give values from the list above, and \
    ingredients by their English name:
    "un cocktail rafraîchissant au gin, pas trop sucré" → spirit gin "gin"; \
    flavor refreshing "rafraîchissant"; avoidFlavor sweet "pas trop sucré"
    "quelque chose d'amer avec du citron vert, sans blanc d'œuf" → flavor bitter "amer"; \
    ingredient lime "citron vert"; avoidIngredient egg white "sans blanc d'œuf"
    """
}

/// The model's output: a short list of criteria, each grounded in a quote from the request so
/// `SearchInterpretation` can drop anything the model made up.
@Generable
struct CocktailSearchFilter {
  @Guide(description: "The criteria the request states, usually one to three", .maximumCount(6))
  var criteria: [Criterion]

  @Generable
  enum Kind {
    case spirit, flavor, avoidFlavor, ingredient, avoidIngredient, technique, strength, glass
  }

  @Generable
  struct Criterion {
    @Guide(description: "The words of the request this criterion comes from, copied exactly")
    var quote: String
    var kind: Kind
    @Guide(
      description: "For spirit, flavor, technique, strength and glass one of: \(vocabulary); "
        + "for ingredients a lowercase ingredient name")
    var value: String

    static let vocabulary =
      (BaseSpirit.allCases.map(\.rawValue)
      + FlavorProfile.allCases.map(\.rawValue) + Technique.allCases.map(\.rawValue)
      + Strength.allCases.map(\.rawValue) + Glass.allCases.map(\.rawValue))
      .joined(separator: ", ")
  }

  /// Keeps criteria whose quote is in `request`, files each value under the vocabulary it belongs
  /// to, then adds what the request names outright.
  func interpretation(request: String, vocabulary: IngredientVocabulary) -> SearchInterpretation {
    let foldedRequest = BrowseItem.fold(request)
    var interpretation = SearchInterpretation()
    for criterion in criteria {
      let quote = BrowseItem.fold(criterion.quote).trimmingCharacters(in: .punctuationCharacters)
      guard !quote.isEmpty, foldedRequest.contains(quote) else { continue }
      let negated = criterion.kind == .avoidFlavor || criterion.kind == .avoidIngredient
      interpretation.add(criterion.value, negated: negated, vocabulary: vocabulary)
    }
    interpretation.addMentions(in: request, vocabulary: vocabulary)
    return interpretation
  }
}
