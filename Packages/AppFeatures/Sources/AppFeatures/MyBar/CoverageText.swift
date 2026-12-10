import CatalogKit
import Foundation

/// How a bar covers recipe lines, in words: row captions on the recipe page and summaries in the
/// Recipes tab. Ingredient names keep their catalog capitalization ("Bourbon for Rye whiskey").
enum CoverageText {
  /// The caption under a recipe line, or `nil` when it needs none (owned as written, a staple).
  ///
  /// - "Squeeze the limes": made from what you own (the derivation's how-to), with its fit when
  ///   it's an approximation.
  /// - "Your White rum": a kind of what the recipe asks for. "Your Gin · ~90%": a stand-in kind or
  ///   parent.
  /// - "Sub: Bourbon · ~85% · rounder, sweeter": a curated substitute.
  /// - "Optional", "Not in your bar": nothing covers it.
  static func caption(
    for line: LineMatch, catalog: any IngredientCatalog = BundledIngredientCatalog.shared
  ) -> String? {
    guard let coverage = line.coverage else {
      guard line.isMissing else { return nil }
      return line.line.isOptional ? "Optional · not in your bar" : "Not in your bar"
    }
    let percent = coverage.score < 0.995 ? Fit.percent(coverage.score) : nil
    switch coverage.relation {
    case .exact:
      guard case .derived(let derivation) = coverage.source else { return nil }
      return join(derivation.how ?? "From your \(inputs(derivation, catalog))", percent)
    case .kind, .parent:
      return join("Your \(catalog.displayName(of: coverage.key))", percent)
    case .substitute(let substitution):
      return join("Sub: \(catalog.displayName(of: coverage.key))", percent, substitution.note)
    }
  }

  /// "Bourbon for Rye whiskey, Aperol for Campari · ~60%": the stand-ins a drink uses and its
  /// overall score.
  static func substitutes(
    in match: BarMatch, catalog: any IngredientCatalog = BundledIngredientCatalog.shared
  ) -> String? {
    let swaps = match.substitutes.map {
      "\(catalog.displayName(of: $0.coverage.key)) for \(name(of: $0.requirement, $0.coverage, catalog))"
    }
    guard !swaps.isEmpty else { return nil }
    return join(swaps.joined(separator: ", "), Fit.percent(match.score))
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
