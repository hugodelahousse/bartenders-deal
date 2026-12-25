import Foundation

/// Reads a recipe from a page's visible text when it has no structured data: a readability-style
/// pass over `HTMLDocument.blocks()` that finds the ingredient list (a run of lines with amounts)
/// and the method after it.
enum PageReader {
  /// The block indices of the most likely ingredient list: the run with the most ingredient
  /// lines, a run under an "Ingredients" heading first. At least two lines.
  static func ingredientRun(in blocks: [HTMLDocument.Block]) -> Range<Int>? {
    var best: (range: Range<Int>, score: Int)?
    var index = 0
    while index < blocks.count {
      guard isIngredientLine(blocks[index].text) else {
        index += 1
        continue
      }
      var end = index + 1
      var count = 1
      var score = weight(blocks[index].text)
      while end < blocks.count {
        if isIngredientLine(blocks[end].text) {
          count += 1
          score += weight(blocks[end].text)
          end += 1
        } else if end + 1 < blocks.count, isGap(blocks[end].text),
          isIngredientLine(blocks[end + 1].text)
        {
          end += 1  // "Ice" or "lime wedge" between two measured lines
        } else {
          break
        }
      }
      // Trailing unmeasured lines that belong to the list: "lime wedge", "Orange twist".
      while end < blocks.count, isTrailingGarnish(blocks[end]) { end += 1 }
      if count >= 2 {
        if hasIngredientsHeading(blocks, before: index) { score += 6 }
        if score > best?.score ?? 0 { best = (index..<end, score) }
      }
      index = end
    }
    return best?.range
  }

  /// A line that reads as "amount + ingredient": short, not a sentence.
  static func isIngredientLine(_ text: String) -> Bool {
    let words = text.split(separator: " ")
    guard text.count <= 140, words.count <= 16, words.count >= 2 else { return false }
    if text.hasSuffix("."), words.count > 8 { return false }
    // "Slice off three coins of cucumber": a step, not one slice.
    let first = words[0].lowercased()
    if ["slice", "add", "shake", "stir", "strain", "pour", "combine", "muddle"].contains(first)
      || WebLine.isFrenchVerb(first)
    {
      return false
    }
    let line = LineAmount(WebLine.normalized(text))
    guard let amount = line.amount, !line.name.isEmpty,
      line.name.split(separator: " ").count <= 8
    else { return false }
    switch amount {
    case .measured, .approximate: return true
    // "1 lime, cut into 4 wedges, divided": only the part before the comma has to be short.
    case .bare:
      return text.prefix { $0 != "," }.split(separator: " ").count <= 6
        && !(text.first?.isNumber == true && text.contains(". "))
    }
  }

  /// Measured volumes count most: they're what a cocktail list is made of.
  private static func weight(_ text: String) -> Int {
    if case .measured(_, _, let unit)? = LineAmount(WebLine.normalized(text)).amount,
      unit.isVolume || unit == .dash
    {
      return 2
    }
    return 1
  }

  private static func isGap(_ text: String) -> Bool {
    text.split(separator: " ").count <= 4 && !text.hasSuffix(":")
  }

  private static func isTrailingGarnish(_ block: HTMLDocument.Block) -> Bool {
    let lower = block.text.lowercased()
    let words = lower.split(whereSeparator: { !$0.isLetter }).map(String.init)
    guard block.kind != .heading, words.count <= 6, !lower.hasSuffix(":") else { return false }
    return words.contains { WebLine.garnishWords.contains($0) } || lower.contains("garnish")
  }

  private static func hasIngredientsHeading(_ blocks: [HTMLDocument.Block], before index: Int)
    -> Bool
  {
    blocks[max(0, index - 3)..<index].contains { block in
      let lower = WebLine.folded(block.text)
      return lower.count <= 40
        && [
          "ingredient", "recipe", "you'll need", "you will need", "what you need", "recette",
          "il vous faut", "il faut",
        ].contains {
          lower.contains($0)
        }
    }
  }

  // MARK: Method

  /// The steps after the ingredient list: what follows a "Method" / "Instructions" heading,
  /// else the sentences right after the list that read as steps.
  static func method(in blocks: [HTMLDocument.Block], after start: Int) -> [String] {
    let window = Array(blocks[start..<min(blocks.count, start + 30)])
    let strong = window.firstIndex { isMethodHeading($0.text, words: strongMethodWords) }
    let weak = window.firstIndex { isMethodHeading($0.text, words: weakMethodWords) }
    var steps: [String] = []
    if let heading = strong ?? weak {
      // "Method: Shake all ingredients…" on one line.
      let text = window[heading].text
      if let colon = text.firstIndex(of: ":") {
        let rest = text[text.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        if !rest.isEmpty { steps.append(rest) }
      }
      var listKind: HTMLDocument.Block.Kind?
      for block in window[(heading + 1)...] {
        if block.kind == .heading || isSectionLabel(block.text) {
          if isGarnishLabel(block.text) || steps.isEmpty { continue }  // Difford's "Garnish"
          break
        }
        // A list of steps ends where the list does.
        if let listKind, listKind == .listItem, block.kind != .listItem { break }
        if listKind == nil { listKind = block.kind }
        steps.append(block.text)
        if steps.count >= 12 { break }
      }
    } else {
      for block in window where steps.count < 12 {
        if isStep(block.text) {
          steps.append(block.text)
        } else if !steps.isEmpty {
          break
        }
      }
    }
    return steps.map(WebLine.unshouted).filter { $0.count > 2 }
  }

  /// Folded: "Préparation", "Méthode", "Étapes", "Réalisation" in French.
  private static let strongMethodWords = [
    "method", "instructions", "directions", "preparation", "steps", "methode", "etapes",
    "realisation", "progression",
  ]
  private static let weakMethodWords = ["how to make", "to make", "comment faire", "pour realiser"]

  private static func isMethodHeading(_ text: String, words: [String]) -> Bool {
    let lower = WebLine.folded(text).trimmingCharacters(in: .punctuationCharacters)
    let head = lower.split(separator: ":").first.map(String.init) ?? lower
    return head.count <= 24 && words.contains { head.hasPrefix($0) }
  }

  /// "Notes", "Garnish", "Prepare", "Editor's Note": a short label that starts another section.
  private static func isSectionLabel(_ text: String) -> Bool {
    let words = text.split(separator: " ")
    return words.count <= 3 && !text.hasSuffix(".") && text.first?.isUppercase == true
  }

  private static func isGarnishLabel(_ text: String) -> Bool {
    ["garnish", "decoration", "garniture"].contains(
      WebLine.folded(text).trimmingCharacters(in: .punctuationCharacters.union(.whitespaces)))
  }

  /// A sentence that starts with a bar verb: "Combine all ingredients with ice and shake".
  private static func isStep(_ text: String) -> Bool {
    var lower = text.lowercased()
    lower = lower.replacingOccurrences(
      of: #"^\s*(step\s*)?\d+[.):]?\s*"#, with: "", options: .regularExpression)
    let first = lower.split(whereSeparator: { !$0.isLetter }).first.map(String.init) ?? ""
    return WebLine.methodVerbs.contains(first) || lower.hasPrefix("if ")
      || WebLine.isFrenchVerb(first)
  }

  // MARK: Title

  /// A short line just above the list that reads as the drink's name ("Paper Plane"), skipping
  /// bylines, dates, yields and section labels.
  static func title(in blocks: [HTMLDocument.Block], before index: Int) -> String? {
    blocks[max(0, index - 8)..<index].reversed().first { block in
      let text = block.text
      let lower = text.lowercased()
      let words = text.split(separator: " ")
      return (1...5).contains(words.count) && !text.contains(":") && !text.hasSuffix(".")
        && text.first?.isLetter == true
        && lower.range(
          of: #"\b(19|20)\d\d\b|^(by|makes|serves|servings?|yield)\b"#, options: .regularExpression)
          == nil
        && ![
          "ingredients", "recipe", "method", "share", "print", "save", "ingrédients", "recette",
          "préparation", "partager", "imprimer",
        ].contains(lower)
        && !WebRecipe.isBoilerplate(text)
    }?.text
  }

  // MARK: Yield

  /// "Servings: 2", "Makes 1 drink", "Serves 4" just above the list.
  static func yield(in blocks: [HTMLDocument.Block], before index: Int) -> String? {
    blocks[max(0, index - 6)..<index].reversed().first { block in
      let lower = block.text.lowercased()
      return lower.count <= 30
        && ["serving", "serves", "makes", "yield", "pour ", "personne", "portion", "verre"]
          .contains { lower.contains($0) }
        && lower.contains(where: \.isNumber)
    }?.text
  }
}
