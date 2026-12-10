import CatalogKit
import Foundation

/// How a bar covers recipe lines, in plain words: row captions on the recipe page and summaries
/// in the Recipes tab. No scores or percentages: a fit reads as "close match" or "in a pinch".
/// Ingredient names keep their catalog capitalization ("Bourbon instead of Rye whiskey").
enum CoverageText {
  /// The caption under a recipe line, or `nil` when it needs none (owned as written, a staple).
  ///
  /// - "Squeeze the limes": made from what you own (the derivation's how-to).
  /// - "Your White rum works": a kind or the generic of what the recipe asks for.
  /// - "Use Bourbon instead · rounder, sweeter": a curated substitute, with its note.
  /// - "In a pinch, use Soda water · no quinine, not sweet": a last-resort substitute.
  /// - "Not in your bar": nothing covers it.
  static func caption(
    for line: LineMatch, catalog: any IngredientCatalog = BundledIngredientCatalog.shared
  ) -> String? {
    guard let coverage = line.coverage else {
      // Optional lines already say so in their note.
      return line.isMissing ? "Not in your bar" : nil
    }
    let name = catalog.displayName(of: coverage.key)
    switch coverage.relation {
    case .exact:
      guard case .derived(let derivation) = coverage.source else { return nil }
      return derivation.how ?? "From your \(inputs(derivation, catalog))"
    case .kind, .parent:
      return "Your \(name) works"
    case .substitute(let substitution):
      let use =
        coverage.fit == .lastResort ? "In a pinch, use \(name)" : "Use \(name) instead"
      return join(use, substitution.note)
    }
  }

  /// "Bourbon instead of Rye whiskey, Aperol instead of Campari": the stand-ins a drink uses.
  static func substitutes(
    in match: BarMatch, catalog: any IngredientCatalog = BundledIngredientCatalog.shared
  ) -> String? {
    let swaps = match.substitutes.map {
      "\(catalog.displayName(of: $0.coverage.key)) instead of \(name(of: $0.requirement, $0.coverage, catalog))"
    }
    guard !swaps.isEmpty else { return nil }
    return swaps.joined(separator: ", ")
  }

  /// How good a stand-in is, in words.
  static func label(_ fit: Fit) -> String {
    switch fit {
    case .equivalent: "Perfect swap"
    case .close: "Close match"
    case .works: "Works"
    case .lastResort: "In a pinch"
    }
  }

  /// The ingredient a stand-in replaces: the wanted key's name, or the line's wording for "or"
  /// lines.
  private static func name(
    of requirement: Requirement, _ coverage: Coverage, _ catalog: any IngredientCatalog
  ) -> String {
    requirement.keys.count == 1 ? catalog.displayName(of: coverage.wanted) : requirement.line
  }

  private static func inputs(_ derivation: Derivation, _ catalog: any IngredientCatalog) -> String {
    let names = derivation.from.filter { !catalog.isStaple($0) }.map(catalog.displayName)
    return ListFormatter.localizedString(byJoining: names)
  }

  private static func join(_ parts: String?...) -> String {
    parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
  }
}
