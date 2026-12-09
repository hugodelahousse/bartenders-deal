import Foundation
import RecipeKit

struct DeterministicRecipeTranscriptParser: RecipeTranscriptParser {
  @concurrent func parse(_ transcript: String) async -> SpokenRecipe {
    Self.extract(transcript)
  }

  static func extract(_ transcript: String) -> SpokenRecipe {
    var recipe = SpokenRecipe()
    let spoken = RecipeTranscriptLimits.input(transcript).replacingOccurrences(
      of: #",\h*\R\h*"#, with: ", ", options: .regularExpression)
    for clause in spoken.replacingOccurrences(
      of: #"[!?;\n]+|(?<!\d)\.|\.(?!\d)"#, with: "\n", options: .regularExpression
    ).split(separator: "\n").map({ clean(String($0)) }) {
      guard !Task.isCancelled else { return SpokenRecipe() }
      if let value = capture(
        #"^(?:name\s*[:,-]?\s+|(?:this|it) is called\s+|this is (?:an? |the )?)(.+)$"#, clause)
      {
        if recipe.name == nil { recipe.name = clean(value) }
      } else if let value = capture(#"^(?:notes?|description)\s*[:,]?\s+(.+)$"#, clause) {
        recipe.notes = [recipe.notes, clean(value)].compactMap { $0 }.joined(separator: " ")
      } else if let value = capture(#"^ingredients?\s*[:,]?\s+(.+)$"#, clause) {
        recipe.ingredients += ingredients(value, allowUnmeasured: true)
      } else if let value = capture(
        #"(?:^|\band\s+)garnish(?:es)?\s*[:,]?\s+(?:with\s+)?(.+)$"#, clause)
      {
        recipe.garnishes += list(value).map(withoutArticle).filter { !$0.isEmpty }
        let instruction =
          hasPrefix(#"^garnish\s+(?:with\s+)?"#, clause)
          ? "Garnish with \(value)" : clause
        recipe.steps.append(instruction)
        applyServing(clause, to: &recipe)
      } else {
        applyServing(clause, to: &recipe)
        let action = capture(
          #"^(?:then\s+)?(?:add|combine|pour|stir|shake|blend|muddle|build|swizzle)\s+(in\s+)?(.+)$"#,
          clause, group: 2)
        let lines = ingredients(action ?? clause)
        recipe.ingredients += lines
        if let step = capture(#"^(?:steps?|method)(?:\s+\d+)?\s*[:,]?\s+(.+)$"#, clause) {
          if SpokenRecipe.techniqueAliases[clean(step).lowercased()] == nil {
            recipe.steps.append(clean(step))
          }
        } else if hasPrefix(
          #"^(?:then\s+)?(?:add|combine|pour|stir|shake|strain|serve|blend|muddle|build|swizzle|top|fill)\b"#,
          clause)
        {
          recipe.steps.append(clause)
        }
      }
    }
    return recipe
  }

  private static func ingredients(
    _ phrase: String, allowUnmeasured: Bool = false
  ) -> [SpokenRecipe.Ingredient] {
    let phrase = phrase.replacingOccurrences(
      of: #"\s+(?:with|over)\s+(?:fresh\s+)?ice\b.*$|\s+(?:into|in)\s+(?:the|an?)\s+.+$"#,
      with: "", options: [.regularExpression, .caseInsensitive])
    if let split = match(measurePattern + #"\s+each(?:\s+of)?\s+(.+)$"#, phrase),
      let quantity = normalizeQuantity(split[0])
    {
      return list(split[2]).map {
        SpokenRecipe.Ingredient(name: withoutArticle($0), quantity: quantity, unit: split[1])
      }
    }
    return list(phrase).compactMap { item in
      if let split = match(measurePattern + #"\s+(?:of\s+)?(.+)$"#, item),
        let quantity = normalizeQuantity(split[0])
      {
        return SpokenRecipe.Ingredient(
          name: withoutArticle(split[2]), quantity: quantity, unit: split[1])
      }
      return allowUnmeasured ? SpokenRecipe.Ingredient(name: withoutArticle(item)) : nil
    }
  }

  private static func applyServing(_ clause: String, to recipe: inout SpokenRecipe) {
    if recipe.technique == nil,
      let value = capture(
        #"^(?:method\s*[:,]?\s+|then\s+)?"# + alternatives(SpokenRecipe.techniqueAliases) + #"\b"#,
        clause)
    {
      recipe.technique = value
    }
    if recipe.glass == nil,
      let value = capture(
        #"(?:^glass\s*[:,]?\s+|\b(?:in|into|use)\s+(?:(?:an?|the)\s+)?(?:chilled\s+)?)"#
          + alternatives(SpokenRecipe.glassAliases) + #"\b"#, clause)
    {
      recipe.glass = value
    }
    if recipe.ice == nil,
      let value = capture(
        #"(?:^ice\s*[:,]?\s+|\bover\s+(?:(?:an?|the)\s+)?|\bserve\s+)"#
          + alternatives(SpokenRecipe.iceAliases) + #"\b"#, clause)
    {
      recipe.ice = value
    }
  }

  private static let measurePattern =
    #"^(.+?)\s*"# + alternatives(SpokenRecipe.unitAliases) + #"\b"#

  private static func normalizeQuantity(_ text: String) -> String? {
    let text = clean(text).lowercased()
    if QuantityText.parse(text) != nil { return text }
    if let fraction = spokenFractions[text] { return fraction }
    if let parts = match(#"^(.+) and (.+)$"#, text),
      let whole = spokenNumbers[parts[0]], let fraction = spokenFractions[parts[1]]
    {
      return "\(whole) \(fraction)"
    }
    return spokenNumbers[text]
  }

  private static let spokenFractions = [
    "half": "1/2", "a half": "1/2", "one half": "1/2",
    "quarter": "1/4", "a quarter": "1/4", "one quarter": "1/4", "three quarters": "3/4",
  ]

  private static let spokenNumbers: [String: String] = {
    let formatter = NumberFormatter()
    formatter.locale = Locale(identifier: "en_US")
    formatter.numberStyle = .spellOut
    var numbers = ["a": "1", "an": "1"]
    for value in 1...100 {
      if let word = formatter.string(from: NSNumber(value: value)) {
        numbers[word] = String(value)
        numbers[word.replacingOccurrences(of: "-", with: " ")] = String(value)
      }
    }
    return numbers
  }()

  private static func alternatives<Value>(_ aliases: [String: Value]) -> String {
    "("
      + aliases.keys.sorted { ($0.count, $0) > ($1.count, $1) }
      .map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|") + ")"
  }

  private static func list(_ text: String) -> [String] {
    text.replacingOccurrences(
      of: #",|\s+(?:and|plus)\s+(?!(?:(?:a|one)\s+)?(?:half|quarter)\b)"#,
      with: "\n", options: [.regularExpression, .caseInsensitive]
    ).split(separator: "\n").map { clean(String($0)) }
      .map {
        $0.replacingOccurrences(
          of: #"^and\s+"#, with: "", options: [.regularExpression, .caseInsensitive])
      }
      .filter { !$0.isEmpty }
  }

  private static func withoutArticle(_ text: String) -> String {
    text.replacingOccurrences(
      of: #"^(?:an?|the)\s+"#, with: "", options: [.regularExpression, .caseInsensitive])
  }

  private static func clean(_ text: String) -> String {
    text.trimmingCharacters(in: .whitespacesAndNewlines)
      .trimmingCharacters(in: CharacterSet(charactersIn: ",:"))
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private static func capture(_ pattern: String, _ text: String, group: Int = 1) -> String? {
    match(pattern, text)?[group - 1]
  }

  private static func hasPrefix(_ pattern: String, _ text: String) -> Bool {
    match(pattern, text) != nil
  }

  private static func match(_ pattern: String, _ text: String) -> [String]? {
    guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
      let result = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
    else { return nil }
    return (1..<result.numberOfRanges).map { index in
      Range(result.range(at: index), in: text).map { String(text[$0]) } ?? ""
    }
  }
}
