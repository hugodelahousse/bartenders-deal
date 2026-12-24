import CatalogKit
import Foundation
import SwiftUI

/// How a bar covers recipe lines, in plain words: row captions on the recipe page and summaries
/// in the Recipes tab. No scores or percentages. A substitute is shown with a swap icon
/// ("Bourbon ⇄ Rye whiskey") and read out in words ("Bourbon instead of Rye whiskey").
/// Ingredient names keep their catalog capitalization.
enum CoverageText {
  /// The SF Symbol for "stands in for".
  static let swapSymbol = "arrow.left.arrow.right"

  /// The caption under a recipe line, or `nil` when it needs none (owned as written, a staple).
  ///
  /// - "Squeeze the limes": made from what you own (the derivation's how-to).
  /// - "Your White rum works": a kind or the generic of what the recipe asks for.
  /// - "⇄ Bourbon · rounder, sweeter": a curated substitute, with its note.
  /// - "⇄ Soda water · in a pinch · no quinine, not sweet": a last-resort substitute.
  /// - "Not in your bar": nothing covers it.
  static func caption(
    for line: LineMatch, catalog: any IngredientCatalog = BundledIngredientCatalog.shared
  ) -> IngredientRow.Status? {
    guard let coverage = line.coverage else {
      // Optional lines already say so in their note.
      return line.isMissing
        ? .init(
          String(
            localized: "Not in your bar",
            comment: "Caption under a recipe ingredient the current bar lacks"))
        : nil
    }
    let name = catalog.displayName(of: coverage.key)
    switch coverage.relation {
    case .exact:
      guard case .derived(let derivation) = coverage.source else { return nil }
      return .init(
        derivation.how
          ?? String(
            localized: "From your \(inputs(derivation, catalog))",
            comment: "Caption under a recipe ingredient made from owned ones; a list"))
    case .kind, .parent:
      return .init(
        String(
          localized: "Your \(name) works",
          comment: "Caption under a recipe ingredient: an owned kind of it does the job"))
    case .substitute(let substitution):
      let pinch =
        coverage.fit == .lastResort
        ? String(
          localized: "in a pinch",
          comment: "Caption fragment after a last-resort substitute's name, between · separators")
        : nil
      return .init(
        join(name, pinch, substitution.note), symbol: swapSymbol,
        spoken: join(
          pinch == nil
            ? String(localized: "Use \(name) instead", comment: "VoiceOver: a substitute to use")
            : String(
              localized: "In a pinch, use \(name)",
              comment: "VoiceOver: a last-resort substitute to use"),
          substitution.note
        ).replacingOccurrences(of: " · ", with: ", "))
    }
  }

  /// The stand-ins a drink uses: what you'd pour, and what it replaces.
  static func swaps(
    in match: BarMatch, catalog: any IngredientCatalog = BundledIngredientCatalog.shared
  ) -> [(use: String, replaces: String)] {
    match.substitutes.map {
      (catalog.displayName(of: $0.coverage.key), name(of: $0.requirement, $0.coverage, catalog))
    }
  }

  /// "⇄ Bourbon for rye whiskey, aperol… " as a `Text`: one small accent glyph leading the line,
  /// then the swaps in words. `nil` without stand-ins.
  static func swapsText(_ swaps: [(use: String, replaces: String)]) -> Text? {
    guard !swaps.isEmpty else { return nil }
    return Text("\(Text.inlineSymbol(swapSymbol, accent: true)) \(swapsLine(swaps))")
  }

  /// "Bourbon for rye whiskey, ginger ale for ginger beer".
  static func swapsLine(_ swaps: [(use: String, replaces: String)]) -> String {
    swaps.enumerated().map { index, swap in
      let use = index == 0 ? swap.use : midSentence(swap.use)
      return String(
        localized: "\(use) for \(midSentence(swap.replaces))",
        comment: "A substitution: the ingredient you pour, then the one it replaces")
    }.joined(separator: ", ")
  }

  /// Lowercases the first letter of a common name ("Rye whiskey" → "rye whiskey") so it reads in
  /// a sentence. One-word names ("Campari", "Cognac", "Bourbon") keep their capital, since many
  /// are brands or places.
  static func midSentence(_ name: String) -> String {
    let words = name.split(separator: " ")
    guard words.count > 1, words.dropFirst().allSatisfy({ $0.first?.isLowercase ?? false }) else {
      return name
    }
    return name.prefix(1).lowercased() + name.dropFirst()
  }

  /// "Bourbon instead of Rye whiskey, Aperol instead of Campari": the same, for VoiceOver.
  static func spokenSwaps(_ swaps: [(use: String, replaces: String)]) -> String {
    swaps.map {
      String(
        localized: "\($0.use) instead of \($0.replaces)",
        comment: "VoiceOver: the ingredient you pour, then the one it replaces")
    }.joined(separator: ", ")
  }

  /// A search result's line (journey 2): "Can make", "Can make with a substitute",
  /// "Missing: Soda water". `nil` for an empty bar, where every drink would say "Missing".
  static func resultLine(for match: BarMatch, barIsEmpty: Bool) -> String? {
    guard !barIsEmpty else { return nil }
    switch match.tier {
    case .makeable:
      return String(localized: "Can make", comment: "Search result: the current bar makes it")
    case .substitutes:
      return String(
        localized: "Can make with a substitute",
        comment: "Search result: the current bar makes it with a stand-in")
    case .missing(let count):
      return count <= 2
        ? String(
          localized: "Missing: \(match.missing.map(\.name).joined(separator: ", "))",
          comment: "Search result, recipe status: what the bar lacks, comma-separated")
        : String(localized: "Missing \(count) ingredients", comment: "Search result")
    }
  }

  /// The recipe page's one line under the title: can I make it (journey 2)? "Can make it at
  /// Home", "Can make it with ⇆ Bourbon for rye whiskey", "Missing: Soda water".
  static func status(for match: BarMatch, barName: String) -> (text: Text, spoken: String) {
    switch match.tier {
    case .makeable:
      let text = String(
        localized: "Can make it at \(barName)", comment: "Recipe page status; the bar's name")
      return (Text(text), text)
    case .substitutes:
      let swaps = swaps(in: match)
      let line = swapsLine(swaps)
      return (
        Text(
          "Can make it with \(swapsText(swaps) ?? Text(line))",
          comment: "Recipe page status; the substitutions it uses"),
        String(
          localized: "Can make it with \(spokenSwaps(swaps))",
          comment: "Recipe page status; the substitutions it uses")
      )
    case .missing:
      let text = String(
        localized: "Missing: \(match.missing.map(\.name).joined(separator: ", "))",
        comment: "Search result, recipe status: what the bar lacks, comma-separated")
      return (Text(text), text)
    }
  }

  /// How good a stand-in is, in words.
  static func label(_ fit: Fit) -> String {
    switch fit {
    case .equivalent:
      String(localized: "Perfect swap", comment: "How good a substitute is: equivalent")
    case .close: String(localized: "Close match", comment: "How good a substitute is: close")
    case .works: String(localized: "Works", comment: "How good a substitute is: workable")
    case .lastResort:
      String(localized: "In a pinch", comment: "How good a substitute is: last resort")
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
