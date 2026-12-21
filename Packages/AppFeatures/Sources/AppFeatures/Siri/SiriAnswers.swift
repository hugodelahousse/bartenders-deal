import CatalogKit
import Foundation
import RecipeKit

/// What the Siri intents say and show, computed from plain values so tests can check it without
/// Siri in the loop. The intents (`SiriIntents.swift`) only look up their inputs and call these.
enum SiriAnswers {}

// MARK: - Name resolution

/// Matches what someone said ("the negroni", "bees knees", "aperol") against names.
///
/// Case, accents, punctuation, a leading article and a trailing "cocktail" are ignored. Ranks an
/// exact match first, then names that start with what was said, then names containing every
/// spoken word.
enum SpokenName {
  /// The candidates matching `query`, best first (stable within a rank). Empty query: none.
  static func rank<T>(_ candidates: [T], _ query: String, name: (T) -> String) -> [T] {
    rank(candidates, query, names: { [name($0)] })
  }

  /// Same, for candidates with several names: each counts by its best-matching one, and at equal
  /// rank the main name (the first) beats the others.
  static func rank<T>(_ candidates: [T], _ query: String, names: (T) -> [String]) -> [T] {
    let spoken = fold(query)
    guard !spoken.isEmpty else { return [] }
    let words = spoken.split(separator: " ")
    var scored: [(Int, Int, T)] = []
    for (index, candidate) in candidates.enumerated() {
      let best = names(candidate).enumerated().compactMap { position, name -> Int? in
        let folded = fold(name)
        let score: Int? =
          if folded == spoken { 3 } else if folded.hasPrefix(spoken) {
            2
          } else if words.allSatisfy(
            { (" " + folded + " ").contains(" \($0)") })
          { 1 } else { nil }
        return score.map { $0 * 2 + (position == 0 ? 1 : 0) }
      }.max()
      if let best { scored.append((best, index, candidate)) }
    }
    return scored.sorted { $0.0 != $1.0 ? $0.0 > $1.0 : $0.1 < $1.1 }.map(\.2)
  }

  /// Lowercased, accents folded, "&" read as "and", punctuation dropped ("Bee's" → "bees"),
  /// single-spaced, without a
  /// leading "a"/"an"/"the" or a trailing "cocktail".
  static func fold(_ text: String) -> String {
    let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
      .lowercased()
      .replacingOccurrences(of: "&", with: " and ")
      .filter { $0 != "'" && $0 != "’" }
    var words = folded.split { !$0.isLetter && !$0.isNumber }.map(String.init)
    if words.count > 1, ["a", "an", "the", "my"].contains(words[0]) { words.removeFirst() }
    if words.count > 1, ["cocktail", "drink"].contains(words[words.count - 1]) {
      words.removeLast()
    }
    return words.joined(separator: " ")
  }
}

// MARK: - What can I make?

extension SiriAnswers {
  /// "What can I make?" against one bar.
  struct WhatCanIMake: Equatable {
    struct Near: Equatable {
      let recipe: Recipe
      /// The one ingredient it lacks ("Campari").
      let missing: String
    }

    let barName: String
    /// Every drink the bar makes as written, by name.
    let canMake: [Recipe]
    /// Drinks the bar makes with stand-ins (bourbon for rye), best first.
    let withSubstitutes: [Recipe]
    /// Drinks one ingredient away, by name. Only filled when nothing is makeable.
    let missingOne: [Near]

    /// How many drinks Siri names out loud (the snippet shows more).
    static let spokenCount = 3
    /// How many rows the snippet shows.
    static let shownCount = 5

    init(barName: String, recipes: [Recipe], bar: Set<IngredientKey>, matcher: BarMatcher = .init())
    {
      let results = matcher.results(for: recipes, bar: bar)
      self.barName = barName
      canMake = results.canMake.map(\.recipe)
      withSubstitutes = results.withSubstitutes.map(\.recipe)
      missingOne =
        canMake.isEmpty && withSubstitutes.isEmpty
        ? results.missingOne.map { Near(recipe: $0.recipe, missing: $0.missing[0].name) } : []
    }

    /// What Siri says.
    var dialog: String {
      let names = canMake.prefix(Self.spokenCount).map(\.name)
      let subs = withSubstitutes.count
      let andSubs =
        subs == 0 ? "" : " With a substitute or two, \(subs == 1 ? "one more" : "\(subs) more")."
      switch canMake.count {
      case 0 where subs > 0:
        let near = withSubstitutes.prefix(Self.spokenCount).map(\.name)
        return
          "Nothing exactly as written at \(barName), but with substitutes you can make "
          + "\(subs == 1 ? "one drink" : "\(subs) drinks"), like the \(SiriAnswers.list(near))."
      case 0 where missingOne.isEmpty:
        return "There's nothing you can make at \(barName) yet. Add a few bottles in Ingredients."
      case 0:
        let near = missingOne.prefix(Self.spokenCount).map {
          "\($0.recipe.name) needs \($0.missing)"
        }
        let count = missingOne.count
        return
          "Nothing yet at \(barName), but \(count == 1 ? "one drink is" : "\(count) drinks are")"
          + " one ingredient away: \(SiriAnswers.list(near))."
      case 1:
        return "At \(barName) you can make one drink: the \(names[0]).\(andSubs)"
      default:
        let more = canMake.count > names.count ? "including the" : "the"
        return
          "At \(barName) you can make \(canMake.count) drinks, \(more) \(SiriAnswers.list(names))."
          + andSubs
      }
    }
  }
}

// MARK: - How do I make X?

extension SiriAnswers {
  /// "How do I make a Negroni?": ingredients in one breath, then how it's mixed and served.
  static func howTo(_ recipe: Recipe, volumeUnit: VolumeUnit = .ml) -> String {
    let quantities = RecipeQuantities(recipe, volumeUnit: volumeUnit)
    let lines = recipe.mixIngredients.map { spokenLine($0, quantity: quantities[$0]) }
    var text = "For \(article(recipe.name)) \(recipe.name), you need \(list(lines))."
    let glass = RecipeFormatting.name(recipe.glass).lowercased()
    text +=
      " \(RecipeFormatting.participle(recipe.technique)), served in \(article(glass)) \(glass)"
    if let garnish = recipe.garnishes.first?.name.lowercased() {
      text += ", garnished with \(article(garnish)) \(garnish)"
    }
    return text + "."
  }

  /// "an" before a vowel sound (roughly: a vowel letter), else "a".
  static func article(_ word: String) -> String {
    "aeiou".contains(word.lowercased().first ?? "x") ? "an" : "a"
  }

  /// "30 ml Gin", "2 dashes Angostura bitters", "Soda water, to top up".
  static func spokenLine(_ ingredient: RecipeIngredient, quantity q: IngredientQuantity) -> String {
    if let guide = q.topUpGuide { return "about \(guide) \(ingredient.name) to top up" }
    switch ingredient.amount {
    case .approximate(.topUp, _)?: return "\(ingredient.name), to top up"
    case .approximate(.toTaste, _)?: return "\(ingredient.name), to taste"
    case .approximate(.splash, _)?: return "a splash of \(ingredient.name)"
    default:
      return ([q.quantity, q.unit ?? ""].filter { !$0.isEmpty } + [ingredient.name])
        .joined(separator: " ")
    }
  }

  /// "a", "a and b", "a, b and c".
  static func list(_ items: [String]) -> String {
    switch items.count {
    case 0: ""
    case 1: items[0]
    default: items.dropLast().joined(separator: ", ") + " and " + items[items.count - 1]
    }
  }
}

// MARK: - Bar edits

extension SiriAnswers {
  /// Adding or removing one ingredient by voice ("Add Aperol to my bar", "I'm out of Campari").
  struct BarEdit: Equatable {
    enum Change: Equatable { case add, remove }

    let change: Change
    let ingredient: String
    let barName: String
    /// The bar already had it (add) or didn't (remove): nothing changed.
    let wasNoOp: Bool
    /// How many more (add) or fewer (remove) drinks the bar makes now.
    let drinkDelta: Int

    var dialog: String {
      switch (change, wasNoOp) {
      case (.add, true): return "\(ingredient) is already in \(barName)."
      case (.remove, true): return "\(ingredient) wasn't in \(barName)."
      case (.add, false):
        let unlocked =
          drinkDelta > 0
          ? " That's \(drinkDelta) more \(drinkDelta == 1 ? "drink" : "drinks")." : ""
        return "Added \(ingredient) to \(barName).\(unlocked)"
      case (.remove, false):
        let lost =
          drinkDelta > 0
          ? " You can't make \(drinkDelta) \(drinkDelta == 1 ? "drink" : "drinks") there now." : ""
        return "Removed \(ingredient) from \(barName).\(lost)"
      }
    }
  }

  /// Applies `change` to the bar `barID` in `bars` (the current bar when `nil`).
  @MainActor
  static func edit(
    _ change: BarEdit.Change, _ key: IngredientKey, in bars: BarStore, barID: Bar.ID? = nil,
    recipes: [Recipe], matcher: BarMatcher = .init()
  ) -> BarEdit {
    let bar = bars.bars.first { $0.id == barID } ?? bars.current
    var ingredients = bar.ingredients
    let wasNoOp: Bool
    switch change {
    case .add: wasNoOp = !ingredients.insert(key).inserted
    case .remove: wasNoOp = ingredients.remove(key) == nil
    }
    let index = matcher.index(recipes)
    let before = index.makeableCount(for: bar.ingredients)
    let after = index.makeableCount(for: ingredients)
    if !wasNoOp { bars.setIngredients(ingredients, of: bar.id) }
    return BarEdit(
      change: change, ingredient: matcher.catalog.displayName(of: key), barName: bar.name,
      wasNoOp: wasNoOp, drinkDelta: abs(after - before))
  }
}
