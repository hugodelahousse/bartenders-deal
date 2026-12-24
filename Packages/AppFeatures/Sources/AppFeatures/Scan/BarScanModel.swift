import CatalogKit
import Observation
import UIKit

/// State of the scan sheet: pick or take a photo, read its labels, review what was found, add
/// the ticked ones to the current bar. Nothing is added without the user's confirmation.
@MainActor
@Observable
final class BarScanModel {
  enum Phase: Equatable {
    case choosing, reading, review
    case failed(String)
  }

  private(set) var phase: Phase
  private(set) var photo: UIImage?
  private(set) var result: BarScanMatcher.Result
  /// Findings ticked to add. Starts as everything found that the bar doesn't have yet.
  var selected: Set<IngredientKey>

  let bars: BarStore
  let isCameraAvailable: Bool
  @ObservationIgnored private let matcher: BarScanMatcher
  @ObservationIgnored private let guesser: (any BottleGuesser)?
  @ObservationIgnored private let readText: @MainActor (UIImage) async throws -> [ScanText]

  init(
    bars: BarStore, matcher: BarScanMatcher, guesser: (any BottleGuesser)? = ModelBottleGuesser(),
    isCameraAvailable: Bool = UIImagePickerController.isSourceTypeAvailable(.camera),
    readText: @escaping @MainActor (UIImage) async throws -> [ScanText] = LabelReader.read
  ) {
    self.bars = bars
    self.matcher = matcher
    self.guesser = guesser
    self.isCameraAvailable = isCameraAvailable
    self.readText = readText
    phase = .choosing
    result = .init()
    selected = []
  }

  /// Opens on the review with results already in: routes, which can't take photos.
  convenience init(
    bars: BarStore, matcher: BarScanMatcher, photo: UIImage?, texts: [ScanText],
    guesses: [String: String] = [:]
  ) {
    self.init(
      bars: bars, matcher: matcher, guesser: nil, isCameraAvailable: true,
      readText: { _ in texts })
    self.photo = photo
    let labels = ScanLabel.group(texts)
    var result = matcher.read(labels)
    result.apply(
      guesses: Self.findings(for: result.unrecognized, matcher: matcher) { guesses[$0.text] })
    show(result)
  }

  var barName: String { bars.current.name }

  func isInBar(_ finding: BarScanMatcher.Finding) -> Bool {
    bars.currentIngredients.contains(finding.key)
  }

  /// Findings the bar doesn't have yet, then the ones it does.
  var findings: [BarScanMatcher.Finding] {
    result.findings.filter { !isInBar($0) } + result.findings.filter(isInBar)
  }

  var toAdd: Set<IngredientKey> { selected.subtracting(bars.currentIngredients) }

  func toggle(_ finding: BarScanMatcher.Finding) {
    guard !isInBar(finding) else { return }
    if selected.contains(finding.key) {
      selected.remove(finding.key)
    } else {
      selected.insert(finding.key)
    }
  }

  /// Adds the ticked findings to the current bar; returns how many were new.
  @discardableResult
  func addSelected() -> Int {
    let new = toAdd
    bars.currentIngredients.formUnion(new)
    return new.count
  }

  func startOver() {
    photo = nil
    result = .init()
    selected = []
    phase = .choosing
  }

  /// Reads `image`'s labels and shows what they match.
  func scan(_ image: UIImage) async {
    photo = image
    phase = .reading
    let texts: [ScanText]
    do {
      texts = try await readText(image)
    } catch {
      phase = .failed(String(localized: "Couldn't read that photo. Try another one."))
      return
    }
    let labels = ScanLabel.group(texts)
    var result = matcher.read(labels)
    if let guesser, guesser.isAvailable, !result.unrecognized.isEmpty {
      // The model is a helper: if it fails, the labels stay unrecognized.
      if let kinds = try? await guesser.guess(result.unrecognized) {
        result.apply(
          guesses: Self.findings(for: result.unrecognized, matcher: matcher) { kinds[$0.id] })
      }
    }
    show(result)
  }

  private func show(_ result: BarScanMatcher.Result) {
    self.result = result
    selected = Set(result.findings.map(\.key)).subtracting(bars.currentIngredients)
    phase = .review
  }

  private static func findings(
    for labels: [ScanLabel], matcher: BarScanMatcher, kind: (ScanLabel) -> String?
  ) -> [(label: ScanLabel, finding: BarScanMatcher.Finding)] {
    labels.compactMap { label in
      kind(label).flatMap { matcher.finding(forKind: $0, in: label) }.map { (label, $0) }
    }
  }
}

extension BarScanMatcher {
  /// The matcher for the bundled catalog, built once.
  static let bundled: BarScanMatcher? = (try? Catalog.bundled()).map { BarScanMatcher(catalog: $0) }
}
