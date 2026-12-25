import FoundationModels
import UIKit
import Vision

/// Reads the text in a photo, on device (Vision's text recognition).
enum LabelReader {
  /// Every line of text in `image`, with where it is. Big photos are scaled down first: label
  /// text is large, and a 12 MP shelf photo would only make recognition slower.
  static func read(_ image: UIImage) async throws -> [ScanText] {
    guard let cgImage = upright(image, maxPixels: 2400) else { return [] }
    return try await read(cgImage, vocabulary: [])
  }

  static func read(_ cgImage: CGImage, vocabulary: [String]) async throws -> [ScanText] {
    var request = RecognizeTextRequest()
    request.recognitionLevel = .accurate
    // Brand names aren't dictionary words; correction turns "Cointreau" into "Contreau".
    request.usesLanguageCorrection = !vocabulary.isEmpty
    request.customWords = vocabulary
    request.minimumTextHeightFraction = 0.008
    // French menus and labels too (#247): "Liqueur d'orange", "citron vert, sirop de sucre".
    let french = Locale.Language(identifier: "fr-FR"),
      english = Locale.Language(identifier: "en-US")
    let interfaceIsFrench = Bundle.main.preferredLocalizations.first?.hasPrefix("fr") == true
    request.recognitionLanguages = interfaceIsFrench ? [french, english] : [english, french]
    let observations = try await request.perform(on: cgImage)
    return observations.compactMap { observation in
      guard let text = observation.topCandidates(1).first?.string else { return nil }
      return ScanText(text, observation.boundingBox.cgRect)
    }
  }

  /// The image drawn upright (camera photos are rotated by EXIF orientation), at most
  /// `maxPixels` on its long side.
  static func upright(_ image: UIImage, maxPixels: CGFloat) -> CGImage? {
    let size = image.size
    let scale = min(1, maxPixels / max(size.width * image.scale, size.height * image.scale))
    let format = UIGraphicsImageRendererFormat()
    format.scale = image.scale * scale
    format.opaque = true
    return UIGraphicsImageRenderer(size: size, format: format)
      .image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
      .cgImage
  }
}

/// Asks the on-device model what kind of bottle a label it couldn't match is ("MONKEY 47
/// SCHWARZWALD" → "gin"). Its answer goes back through `BarScanMatcher.finding(forKind:in:)`
/// and is always marked a guess.
@MainActor
protocol BottleGuesser {
  var isAvailable: Bool { get }
  /// Kinds for the labels, by label id; labels the model can't place are left out.
  func guess(_ labels: [ScanLabel]) async throws -> [ScanLabel.ID: String]
}

/// The real guesser, Foundation Models.
@MainActor
final class ModelBottleGuesser: BottleGuesser {
  private let model = SystemLanguageModel.default

  var isAvailable: Bool { model.availability == .available && model.supportsLocale() }

  func guess(_ labels: [ScanLabel]) async throws -> [ScanLabel.ID: String] {
    guard isAvailable, !labels.isEmpty else { return [:] }
    let session = LanguageModelSession(model: model, instructions: Self.instructions)
    let prompt = labels.prefix(12)
      .map { "Label \($0.id): \($0.lines.joined(separator: " / "))" }
      .joined(separator: "\n")
    let response = try await session.respond(
      to: prompt, generating: BottleGuesses.self,
      options: GenerationOptions(samplingMode: .greedy))
    var kinds: [ScanLabel.ID: String] = [:]
    let ids = Set(labels.map(\.id))
    for guess in response.content.labels where ids.contains(guess.label) {
      let kind = guess.kind.trimmingCharacters(in: .whitespaces)
      if !kind.isEmpty, kind.lowercased() != "unknown" { kinds[guess.label] = kind }
    }
    return kinds
  }

  static let instructions = """
    You identify bottles on a home bar shelf from the text on their labels, read by a camera. \
    For each label, say what kind of drink the bottle holds, in generic words a cocktail recipe \
    would use: "London dry gin", "orange liqueur", "sweet vermouth", "aged rum", "bourbon", \
    "aromatic bitters", "tonic water". Answer "unknown" when the text doesn't say or you don't \
    know the product. Never guess from a single unreadable word. Labels may be in French; answer \
    in English all the same: "Liqueur d'orange" → "orange liqueur", "Rhum vieux" → "aged rum".
    """
}

@Generable
struct BottleGuesses {
  @Guide(description: "One entry per label", .maximumCount(12))
  var labels: [Guess]

  @Generable
  struct Guess {
    @Guide(description: "The label's number")
    var label: Int
    @Guide(description: "The kind of drink, e.g. \"London dry gin\", or \"unknown\"")
    var kind: String
  }
}

/// A guesser with fixed answers, for routes and tests (keyed by the label's text).
struct FixedBottleGuesser: BottleGuesser {
  var answers: [String: String]
  var isAvailable = true

  func guess(_ labels: [ScanLabel]) async throws -> [ScanLabel.ID: String] {
    var kinds: [ScanLabel.ID: String] = [:]
    for label in labels { kinds[label.id] = answers[label.text] }
    return kinds
  }
}
