import Foundation
import RecipeKit

/// An amount as written on a scribbled ingredient line, before the recipe-wide pass decides what
/// a bare number means and converts volumes to the preferred unit.
enum WrittenAmount: Equatable {
  case measured(Double, upTo: Double?, MeasureUnit)
  /// A number with no unit ("3/4 sweet vermouth"): ounces or millilitres depending on the rest
  /// of the recipe, or a count for things like eggs and cherries.
  case bare(Double, upTo: Double?)
  case approximate(Approximation, MeasureUnit?)
}

/// One scribbled ingredient line split into amount, name and qualifiers:
/// "2oz rye" → 2 oz · "rye"; "couple dashes angostura" → 2 dashes · "angostura";
/// "top with soda" → top up · "soda"; "half an ounce of lime juice, fresh" → ½ oz · "lime juice"
/// · note "fresh".
///
/// French lines read the same way (#247): "4,5 cl de gin" → 45 ml · "gin"; "2 traits d'Angostura"
/// → 2 dashes · "angostura"; "1 cuillère de bar de sirop" → 1 barspoon · "sirop"; "compléter à
/// l'eau gazeuse" → top up · "eau gazeuse". The decimal comma and "de"/"d'" stay out of the name.
struct LineAmount: Equatable {
  var amount: WrittenAmount?
  var name: String
  var note: String?
  var isOptional = false
  /// The amount was read from a unit we only approximate ("2 parts", "a shot").
  var isUncertain = false

  /// Parses `line`. The name keeps the line's own words (minus the amount), cleaned of filler
  /// like "of" and trailing punctuation.
  init(_ line: String) {
    var text = Self.prepare(line)
    // Qualifiers first, so they don't end up in the name.
    if let range = text.range(
      of:
        #"\(?\b(optional|if you like|if desired|facultatifs?|facultatives?|optionnel(le)?s?|si vous le souhaitez)(?![\p{L}])\)?"#,
      options: .regularExpression)
    {
      isOptional = true
      text.removeSubrange(range)
    }
    var notes: [String] = []
    while let open = text.firstIndex(of: "("), let close = text[open...].firstIndex(of: ")") {
      let inside = text[text.index(after: open)..<close].trimmingCharacters(in: .whitespaces)
      if !inside.isEmpty { notes.append(inside) }
      text.removeSubrange(open...close)
    }
    if let range = text.range(
      of: #"\b(to taste|selon (le|votre) goût|au goût|à volonté)(?![\p{L}])"#,
      options: .regularExpression)
    {
      text.removeSubrange(range)
      amount = .approximate(.toTaste, nil)
    }

    var tokens = Self.tokens(text)
    if amount == nil, let leading = Self.leadingAmount(&tokens) {
      amount = leading.amount
      isUncertain = leading.uncertain
    }
    // "rye, 2 oz" / "rye - 2oz" / "soda to top": the amount after the name.
    if amount == nil, let trailing = Self.trailingAmount(&tokens) {
      amount = trailing.amount
      isUncertain = trailing.uncertain
    }

    var rest = tokens.joined(separator: " ")
      .replacingOccurrences(of: "d' ", with: "d'").replacingOccurrences(of: "l' ", with: "l'")
    // "lime juice, freshly squeezed": what follows the first comma qualifies the name.
    if let comma = rest.firstIndex(of: ",") {
      let after = rest[rest.index(after: comma)...].trimmingCharacters(in: .whitespaces)
      if !after.isEmpty { notes.append(after) }
      rest = String(rest[..<comma])
    }
    rest = Self.cleanName(rest)

    // "1 morceau de sucre" is a sugar cube; other "morceaux" are pieces.
    if case .measured(let value, let upTo, .piece)? = amount, Self.isSugar(rest),
      line.lowercased().contains("morceau")
    {
      amount = .measured(value, upTo: upTo, .cube)
    }

    // "6 mint leaves", "2 lime wedges", "1 sugar cube": the count unit comes after the name.
    if case .bare(let value, let upTo)? = amount, let (unit, name) = Self.trailingCountUnit(rest) {
      amount = .measured(value, upTo: upTo, unit)
      rest = name
    }
    name = rest
    note = notes.isEmpty ? nil : notes.joined(separator: ", ")
  }

  // MARK: Tokens

  /// Lowercased, vulgar fractions spelled out, numbers split from units ("2oz" → "2 oz").
  static func prepare(_ line: String) -> String {
    var text = line.lowercased().replacingOccurrences(of: "’", with: "'")
    // The decimal comma: "4,5 cl" is 4.5 cl, never two parts of a list.
    text = text.replacingOccurrences(
      of: #"(\d),(\d)"#, with: "$1.$2", options: .regularExpression)
    // "demi-cuillère", "c. à c."
    text = text.replacingOccurrences(of: "demi-", with: "demi ")
    for (glyph, fraction) in vulgarFractions {
      text = text.replacingOccurrences(of: String(glyph), with: " \(fraction) ")
    }
    text = text.replacingOccurrences(of: "⁄", with: "/")
    text = text.replacingOccurrences(of: "–", with: "-").replacingOccurrences(of: "—", with: "-")
    // "2oz" → "2 oz", "1.5cl" → "1.5 cl"; "6-8" stays a range.
    text = text.replacingOccurrences(
      of: #"(\d)([a-z])"#, with: "$1 $2", options: .regularExpression)
    // "1 -1/2" and "1-1/2" are mixed numbers, not ranges.
    text = text.replacingOccurrences(
      of: #"\b(\d+)\s*-\s*(\d+/\d+)"#, with: "$1 $2", options: .regularExpression)
    // "6 - 8" → "6-8", "6 to 8" → "6-8" between numbers, and the French "6 à 8".
    text = text.replacingOccurrences(
      of: #"(\d)\s*(-|to|à|a)\s*(\d)"#, with: "$1-$3", options: .regularExpression)
    return text
  }

  static func tokens(_ text: String) -> [String] {
    text.replacingOccurrences(of: ",", with: " , ")
      .split(whereSeparator: \.isWhitespace)
      .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ":;*•")) }
      .filter { !$0.isEmpty && $0 != "-" }
      .flatMap(splitElision)
  }

  /// French elisions as their own token, so "d'angostura" reads as "d'" + "angostura".
  private static func splitElision(_ token: String) -> [String] {
    for prefix in ["d'", "l'", "qu'"] where token.hasPrefix(prefix) && token.count > prefix.count {
      return [prefix, String(token.dropFirst(prefix.count))]
    }
    return [token]
  }

  /// Folded for comparing with the word lists: "complétez" → "completez".
  private static func folded(_ token: String) -> String {
    token.folding(options: [.diacriticInsensitive], locale: nil)
  }

  private static func isSugar(_ name: String) -> Bool {
    let words = IngredientMatcher.words(name)
    return words.first == "sucre" || words.first == "sugar"
  }

  private static let vulgarFractions: [Character: String] = [
    "¼": "1/4", "½": "1/2", "¾": "3/4", "⅓": "1/3", "⅔": "2/3", "⅛": "1/8", "⅜": "3/8",
    "⅝": "5/8", "⅞": "7/8",
  ]

  // MARK: Amounts

  private typealias Found = (amount: WrittenAmount, uncertain: Bool)

  /// Reads an amount at the start of `tokens` and removes it.
  private static func leadingAmount(_ tokens: inout [String]) -> Found? {
    var i = 0
    func peek(_ offset: Int = 0) -> String? {
      tokens.indices.contains(i + offset) ? tokens[i + offset] : nil
    }
    func finish(_ found: Found) -> Found {
      if peek() == "of" { i += 1 }
      // "de", "d'", "de la", "du", "des"
      if let word = peek(), ["de", "d'", "du", "des"].contains(word) {
        i += 1
        if word == "de", let next = peek(), ["la", "l'"].contains(next) { i += 1 }
      }
      tokens.removeFirst(i)
      return found
    }

    // "top with soda", "top up with soda", "fill with ginger beer"
    if let first = peek(), ["top", "fill", "topped", "finish"].contains(first) {
      i += 1
      while let word = peek(), ["up", "off", "with", "it"].contains(word) { i += 1 }
      if i > 1 || first == "top" { return finish((.approximate(.topUp, nil), false)) }
      i = 0
    }
    // "compléter à l'eau gazeuse", "compléter de tonic", "allonger au ginger beer"
    if let first = peek().map(folded), Self.frenchTopVerbs.contains(first) {
      i += 1
      while let word = peek().map(folded),
        ["a", "au", "avec", "de", "d'", "du", "la", "l'", "le", "par"]
          .contains(word)
      {
        i += 1
      }
      tokens.removeFirst(i)
      return (.approximate(.topUp, nil), false)
    }

    // Articles and "a couple of", "a few", "several", "a splash of".
    var sawArticle = false
    if let first = peek(), ["a", "an", "un", "une"].contains(first) {
      sawArticle = true
      i += 1
    }
    if let word = peek(), ["few", "several", "some", "quelques", "plusieurs"].contains(word) {
      i += 1
      if let unit = peek().flatMap(unit) {
        i += 1
        return finish((.approximate(.few, unit.unit), false))
      }
      return word == "some" ? nil : finish((.approximate(.few, nil), false))
    }
    if let word = peek(),
      ["splash", "splashes", "dribble", "drizzle", "filet", "soupçon", "giclée"]
        .contains(word)
    {
      i += 1
      return finish((.approximate(.splash, nil), false))
    }
    // "un peu de"
    if sawArticle, peek() == "peu" {
      i += 1
      return finish((.approximate(.splash, nil), false))
    }

    guard let (value, upTo) = number(at: &i, in: tokens) else {
      // "a dash of", "a barspoon of": the article is the number.
      // "pinch of salt", "dash orange bitters": a unit alone is one of it.
      if i == (sawArticle ? 1 : 0),
        let found = multiWordUnit(tokens, at: i) ?? peek().flatMap(unit)
          ?? twoWordUnit(peek(), peek(1))
      {
        i += found.width
        let total = 1 + andAHalf(at: &i, in: tokens)
        return finish(measured(total, upTo: nil, found))
      }
      return nil
    }
    var total = value
    // "2 and a half oz", "1 & 1/2 oz"
    total += andAHalf(at: &i, in: tokens)

    if let word = peek(), ["splash", "splashes"].contains(word) {
      i += 1
      return finish((.approximate(.splash, nil), false))
    }
    guard
      let found = multiWordUnit(tokens, at: i) ?? peek().flatMap(unit)
        ?? twoWordUnit(peek(), peek(1))
    else {
      return finish((.bare(total, upTo: upTo), false))
    }
    i += found.width
    // "an ounce and a half"
    total += andAHalf(at: &i, in: tokens)
    return finish(measured(total, upTo: upTo, found))
  }

  /// "rye, 2 oz", "rye 2oz", "soda to top", "ginger beer, top up".
  private static func trailingAmount(_ tokens: inout [String]) -> Found? {
    let joined = tokens.joined(separator: " ")
    if let range = joined.range(
      of: #"[\s,]*\b(to top|to fill|top( up)?|fill( up)?|pour compléter|à compléter|en top)\s*$"#,
      options: .regularExpression),
      range.lowerBound > joined.startIndex
    {
      tokens = Self.tokens(String(joined[..<range.lowerBound]))
      return (.approximate(.topUp, nil), false)
    }
    // Find the last number and try to read an amount from there to the end.
    guard let start = tokens.lastIndex(where: { isNumberToken($0) }), start > 0 else {
      return nil
    }
    var tail = Array(tokens[start...])
    // A bare trailing number ("… in 1998") is not an amount.
    guard let found = leadingAmount(&tail), tail.isEmpty || tail == [","] else { return nil }
    if case .bare = found.amount { return nil }
    tokens = Array(tokens[..<start])
    while let last = tokens.last, [",", "-", "x"].contains(last) { tokens.removeLast() }
    return found
  }

  private static func measured(_ value: Double, upTo: Double?, _ found: FoundUnit) -> Found {
    let factor = found.factor
    guard let unit = found.unit else {  // splash-like units with a count
      return (.approximate(.splash, nil), false)
    }
    return (
      .measured(value * factor, upTo: upTo.map { $0 * factor }, unit), found.uncertain
    )
  }

  private static func andAHalf(at i: inout Int, in tokens: [String]) -> Double {
    let rest = tokens.dropFirst(i).prefix(3)
    if rest.starts(with: ["et", "demi"]) || rest.starts(with: ["et", "demie"]) {
      i += 2
      return 0.5
    }
    if rest.starts(with: ["and", "a", "half"]) || rest.starts(with: ["&", "a", "half"]) {
      i += 3
      return 0.5
    }
    if rest.starts(with: ["and", "1/2"]) || rest.starts(with: ["&", "1/2"]) {
      i += 2
      return 0.5
    }
    return 0
  }

  static func isNumberToken(_ token: String) -> Bool {
    numeric(token) != nil || range(token) != nil || numberWords[token] != nil
  }

  /// A number at `i`: "2", "1.5", "0,75", "3/4", "1 1/2", "6-8", "two", "half", "three quarters",
  /// "a couple of" (2). Advances `i` past it.
  private static func number(at i: inout Int, in tokens: [String]) -> (Double, Double?)? {
    guard tokens.indices.contains(i) else { return nil }
    let token = tokens[i]
    if let (low, high) = range(token) {
      i += 1
      return (low, high)
    }
    if var value = numeric(token) {
      i += 1
      // "1 1/2"
      if tokens.indices.contains(i), tokens[i].contains("/"), let fraction = numeric(tokens[i]) {
        value += fraction
        i += 1
      }
      // "3 quarters"
      if tokens.indices.contains(i), ["quarter", "quarters"].contains(tokens[i]) {
        value *= 0.25
        i += 1
      }
      return (value, nil)
    }
    if token == "couple" {
      i += 1
      if tokens.indices.contains(i), tokens[i] == "of" { i += 1 }
      return (2, nil)
    }
    guard var value = numberWords[token] else { return nil }
    i += 1
    // "three quarters", "three-quarters"
    if tokens.indices.contains(i), ["quarter", "quarters"].contains(tokens[i]) {
      value *= 0.25
      i += 1
    }
    // "half an ounce", "half a barspoon"
    if token == "half" || token == "quarter", tokens.indices.contains(i),
      ["a", "an"].contains(tokens[i])
    {
      i += 1
    }
    return (value, nil)
  }

  private static func numeric(_ token: String) -> Double? {
    let token = token.replacingOccurrences(of: ",", with: ".")
    if let slash = token.firstIndex(of: "/") {
      guard let n = Double(token[..<slash]), let d = Double(token[token.index(after: slash)...]),
        d > 0
      else { return nil }
      return n / d
    }
    guard let value = Double(token), value > 0, value.isFinite else { return nil }
    return value
  }

  private static func range(_ token: String) -> (Double, Double)? {
    let parts = token.split(separator: "-")
    guard parts.count == 2, let low = numeric(String(parts[0])),
      let high = numeric(String(parts[1])), high > low
    else { return nil }
    return (low, high)
  }

  private static let numberWords: [String: Double] = [
    "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8,
    "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "half": 0.5, "quarter": 0.25,
    "three-quarters": 0.75, "three-quarter": 0.75, "single": 1, "double": 2,
    "deux": 2, "trois": 3, "quatre": 4, "cinq": 5, "sept": 7, "huit": 8, "neuf": 9, "dix": 10,
    "onze": 11, "douze": 12, "demi": 0.5, "demie": 0.5,
  ]

  /// "compléter", "allonger": the French top.
  private static let frenchTopVerbs: Set<String> = [
    "completer", "completez", "complete", "allonger", "allongez", "rallonger",
  ]

  // MARK: Units

  struct FoundUnit {
    /// `nil` for splash-like amounts.
    var unit: MeasureUnit?
    var factor = 1.0
    var uncertain = false
    var width = 1
  }

  private static func unit(_ token: String) -> FoundUnit? {
    let token = token.trimmingCharacters(in: .punctuationCharacters)
    if let unit = units[token] { return FoundUnit(unit: unit) }
    switch token {
    case "cl", "centiliter", "centiliters", "centilitre", "centilitres":
      return FoundUnit(unit: .ml, factor: 10)
    case "dose", "doses":  // a French "dose" is a jigger's measure: say so
      return FoundUnit(unit: .ml, factor: 40, uncertain: true)
    case "cuillère", "cuillères", "cuillere", "cuilleres", "cuiller", "cuillers":
      // On its own in a cocktail recipe, a bar spoon; but it could be any spoon.
      return FoundUnit(unit: .barSpoon, uncertain: true)
    case "part", "parts":  // proportions: read as ounces, but say so
      return FoundUnit(unit: .oz, uncertain: true)
    case "shot", "shots", "jigger", "jiggers":
      return FoundUnit(unit: .oz, factor: 1.5, uncertain: true)
    case "splash", "splashes":
      return FoundUnit(unit: nil)
    default:
      return nil
    }
  }

  /// "cuillère de bar", "cuillère à café", "c. à s.": French spoons, three words.
  private static func multiWordUnit(_ tokens: [String], at i: Int) -> FoundUnit? {
    guard i + 2 < tokens.count else { return nil }
    let first = folded(tokens[i]).trimmingCharacters(in: .punctuationCharacters)
    let middle = folded(tokens[i + 1])
    let last = folded(tokens[i + 2]).trimmingCharacters(in: .punctuationCharacters)
    let spoon = ["cuillere", "cuilleres", "cuiller", "cuillers", "c"].contains(first)
    guard spoon else { return nil }
    switch (middle, last) {
    case ("de", "bar"), ("a", "melange"): return FoundUnit(unit: .barSpoon, width: 3)
    case ("a", "cafe"), ("a", "c"), ("a", "the"): return FoundUnit(unit: .teaspoon, width: 3)
    case ("a", "soupe"), ("a", "s"): return FoundUnit(unit: .tablespoon, width: 3)
    default: return nil
    }
  }

  private static func twoWordUnit(_ first: String?, _ second: String?) -> FoundUnit? {
    guard let first, let second else { return nil }
    switch (first, second.trimmingCharacters(in: .punctuationCharacters)) {
    case ("fl", "oz"), ("fl.", "oz"), ("fluid", "ounce"), ("fluid", "ounces"):
      return FoundUnit(unit: .oz, width: 2)
    case ("bar", "spoon"), ("bar", "spoons"): return FoundUnit(unit: .barSpoon, width: 2)
    default: return nil
    }
  }

  private static let units: [String: MeasureUnit] = [
    "oz": .oz, "ozs": .oz, "ounce": .oz, "ounces": .oz,
    "ml": .ml, "mls": .ml, "milliliter": .ml, "milliliters": .ml, "millilitre": .ml,
    "millilitres": .ml,
    "barspoon": .barSpoon, "barspoons": .barSpoon, "bsp": .barSpoon,
    "tsp": .teaspoon, "teaspoon": .teaspoon, "teaspoons": .teaspoon,
    "tbsp": .tablespoon, "tablespoon": .tablespoon, "tablespoons": .tablespoon,
    "dash": .dash, "dashes": .dash, "ds": .dash,
    "drop": .drop, "drops": .drop,
    "leaf": .leaf, "leaves": .leaf,
    "sprig": .sprig, "sprigs": .sprig,
    "slice": .slice, "slices": .slice, "wheel": .slice, "wheels": .slice,
    "wedge": .wedge, "wedges": .wedge,
    "cube": .cube, "cubes": .cube,
    "pinch": .pinch, "pinches": .pinch,
    "piece": .piece, "pieces": .piece, "whole": .piece,
    // French (#247)
    "trait": .dash, "traits": .dash, "goutte": .drop, "gouttes": .drop,
    "feuille": .leaf, "feuilles": .leaf, "brin": .sprig, "brins": .sprig,
    "rondelle": .slice, "rondelles": .slice, "tranche": .slice, "tranches": .slice,
    "quartier": .wedge, "quartiers": .wedge, "pincée": .pinch, "pincées": .pinch,
    "pincee": .pinch, "pincees": .pinch, "morceau": .piece, "morceaux": .piece,
    "càc": .teaspoon, "cac": .teaspoon, "càs": .tablespoon,
  ]

  /// "mint leaves" → leaf · "mint"; "lime wedges" → wedge · "lime".
  private static func trailingCountUnit(_ name: String) -> (MeasureUnit, String)? {
    var words = name.split(separator: " ").map(String.init)
    guard words.count >= 2, let last = words.last, let unit = units[last],
      [.leaf, .sprig, .slice, .wedge, .cube].contains(unit)
    else { return nil }
    words.removeLast()
    return (unit, words.joined(separator: " "))
  }

  /// Drops filler ("of", "the", "fresh squeezed" stays) and stray punctuation.
  static func cleanName(_ text: String) -> String {
    var words = text.split(separator: " ").map(String.init)
    while let first = words.first,
      [
        "of", "the", "with", "some", "a", "an", "and", "lots", "plenty", "more", "de", "d'", "du",
        "des", "la", "le", "les", "l'", "un", "une", "avec", "à", "au", "aux",
      ].contains(first)
    {
      words.removeFirst()
    }
    while let last = words.last,
      ["of", "and", "&", ",", ".", "to", "with", "plus", "de", "d'", "et", "avec"].contains(last)
    {
      words.removeLast()
    }
    return words.joined(separator: " ")
      .trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters))
  }
}
