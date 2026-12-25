import Foundation
import RecipeKit

/// Turns a `WebRecipe` (lines as the page wrote them) into a `ParsedRecipe` for review, through
/// the same `RecipeAssembler` as free text: amounts, units, catalog matching, method/glass/ice
/// keywords and the uncertain fields all work the same way. Only the web's quirks are handled
/// here: "1-ounce gin", "30ml / 1 oz lime juice", garnish and ice lines mixed into the
/// ingredients, SEO titles, and amounts written for a batch.
struct WebRecipeReader: Sendable {
  var assembler: RecipeAssembler
  /// Drink names the app knows (the library's), to find the drink in a headline-style title.
  var knownNames: [String] = []

  func parsed(_ web: WebRecipe) -> ParsedRecipe {
    var sketch = RecipeSketch()
    sketch.name = WebLine.drinkName(web.name, known: knownNames, matcher: assembler.matcher)
    var estimated: Set<Int> = []
    for raw in web.ingredients {
      // "small handful mint leaves, plus extra sprig to serve"
      let (line, extra) = WebLine.splitServingExtra(raw)
      if let extra { sketch.garnishes.append(RecipeAssembler.capitalized(extra)) }
      switch WebLine.classify(line) {
      case .ice:
        continue
      case .garnish(let text):
        sketch.garnishes += RecipeSketch.splitList(text).map(RecipeAssembler.capitalized)
      case .ingredient(let text):
        if WebLine.isEstimate(line) { estimated.insert(sketch.ingredients.count) }
        sketch.ingredients.append(.init(text: text, nameHint: nameHint(text)))
      }
    }
    sketch.steps = web.steps.map(WebLine.cleanStep).filter { !$0.isEmpty }
    if sketch.garnishes.isEmpty {
      sketch.garnishes = sketch.steps.compactMap(WebLine.garnish(inStep:)).prefix(1)
        .flatMap(RecipeSketch.splitList).map(RecipeAssembler.capitalized)
    }
    let source =
      ([sketch.name ?? ""] + sketch.ingredients.map(\.text) + sketch.garnishes
      + sketch.steps).joined(separator: "\n")
    var parsed = assembler.assemble(sketch, source: source)
    if parsed.ingredients.count == sketch.ingredients.count {
      parsed.uncertain.formUnion(estimated.map(ParsedRecipe.Field.ingredient))
    }
    if let servings = batchServings(parsed, yield: web.yield) {
      parsed.ingredients = parsed.ingredients.map { ingredient in
        var ingredient = ingredient
        if case .measured(var measure)? = ingredient.amount {
          measure.value /= Double(servings)
          measure.upTo = measure.upTo.map { $0 / Double(servings) }
          if measure.unit == .ml {
            measure.value = (measure.value * 2).rounded() / 2
          }
          ingredient.amount = .measured(measure)
        }
        return ingredient
      }
      parsed.notes.insert(
        String(
          localized: "The page's amounts were for \(servings) drinks.",
          comment: "Note on an imported recipe whose page gave amounts for a batch"),
        at: 0)
    }
    return parsed
  }

  /// "3⁄4 oz Herbal liqueur, Green Chartreuse": the catalog knows the part after the comma.
  private func nameHint(_ text: String) -> String? {
    let line = LineAmount(text)
    guard let note = line.note, assembler.matcher.match(line.name) == nil,
      assembler.matcher.match(note) != nil
    else { return nil }
    return note
  }

  /// The number of drinks the amounts make, when the page wrote them for a batch: a yield of 2
  /// or more and enough liquid for that many (Imbibe says "10" for one daiquiri).
  private func batchServings(_ parsed: ParsedRecipe, yield: String?) -> Int? {
    guard let yield,
      let range = yield.range(of: #"\d+"#, options: .regularExpression),
      let servings = Int(yield[range]), (2...12).contains(servings)
    else { return nil }
    let ml = parsed.ingredients.reduce(0.0) { total, ingredient in
      guard case .measured(let measure)? = ingredient.amount, measure.unit.isVolume,
        let ml = measure.converted(to: .ml)
      else { return total }
      return total + ml.value
    }
    return ml >= Double(servings) * 60 ? servings : nil
  }
}

/// The web's ways of writing a recipe line, a step or a title.
enum WebLine {
  enum Kind: Equatable {
    case ingredient(String)
    case garnish(String)
    /// "Ice", "Cubed ice": what the drink is served on, not an ingredient.
    case ice
  }

  static func classify(_ raw: String) -> Kind {
    let text = normalized(raw)
    let lower = text.lowercased()
    let words = lower.split(whereSeparator: { !$0.isLetter }).map(String.init)
    let iceWords: Set<String> = [
      "ice", "cubed", "crushed", "cubes", "cube", "large", "big", "lots", "of", "to", "serve",
      "for", "serving", "shaking", "and", "plenty", "cracked",
      // French, folded: "Glaçons", "Glace pilée pour servir"
      "glace", "glacons", "glacon", "pilee", "concassee", "de", "pour", "servir", "en", "cubes",
      "gros", "et", "le", "la", "du", "shaker",
    ]
    let foldedWords = words.map(folded)
    if words.contains("ice"), words.allSatisfy(iceWords.contains) { return .ice }
    if foldedWords.contains(where: { $0 == "glace" || $0.hasPrefix("glacon") }),
      foldedWords.allSatisfy(iceWords.contains)
    {
      return .ice
    }
    if let garnish = garnishText(text) { return .garnish(garnish) }
    let line = LineAmount(text)
    // "2 cups (500 ml) ice cubes"
    let nameWords = line.name.split(whereSeparator: { !$0.isLetter }).map(String.init)
    if nameWords.contains("ice"), nameWords.allSatisfy(iceWords.contains) { return .ice }
    let foldedName = nameWords.map(folded)
    if foldedName.contains(where: { $0 == "glace" || $0.hasPrefix("glacon") }),
      foldedName.allSatisfy(iceWords.contains)
    {
      return .ice
    }
    let namesGarnish: Bool =
      switch line.amount {
      case nil: words.contains(where: garnishWords.contains)
      // "1 lime, cut into 4 wedges" is a lime, whatever it's cut into.
      case .bare?, .measured(_, _, .piece)?: nameWords.contains(where: garnishWords.contains)
      // "3 lime wedges" go on the glass; "3 slices of cucumber" go in the drink.
      case .measured(_, _, .slice)?, .measured(_, _, .wedge)?:
        nameWords.contains(where: ["lime", "lemon", "orange", "grapefruit"].contains)
      default: false
      }
    if namesGarnish, words.count <= 6,
      !words.contains(where: ["juice", "syrup", "liqueur", "bitters"].contains)
    {
      return .garnish(text)
    }
    return .ingredient(text)
  }

  /// The garnish a line names: "1 orange peel, for garnish", "To Garnish: Sprig of Fresh Mint",
  /// "Coarse salt (for rimming the glass)".
  private static func garnishText(_ text: String) -> String? {
    let patterns = [
      #"(?i)^\s*(to\s+)?garnish(es)?\s*:\s*(?<g>.+)$"#,
      #"(?i)^(?<g>.+?)[\s,]*\(?\s*(for|to|as)\s+(the\s+)?(garnish|garnishing|serve|serving)\b.*$"#,
      #"(?i)^(?<g>.+?)[\s,]*\(?\s*for\s+(the\s+)?(glass\s+)?(rim|rimming)\b.*$"#,
      // French: "Décoration : zeste d'orange", "1 zeste d'orange (pour décorer)"
      #"(?i)^\s*(d[ée]coration|garniture)\s*:\s*(?<g>.+)$"#,
      #"(?i)^(?<g>.+?)[\s,]*\(?\s*(pour\s+(la\s+)?d[ée]cor(er|ation)|en\s+d[ée]coration|pour\s+(le\s+)?service|pour\s+servir)\b.*$"#,
      #"(?i)^(?<g>.+?)[\s,]*\(?\s*pour\s+(givrer|le\s+bord)\b.*$"#,
    ]
    for pattern in patterns {
      guard let regex = try? NSRegularExpression(pattern: pattern),
        let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
        let range = Range(match.range(withName: "g"), in: text)
      else { continue }
      let garnish = String(text[range]).trimmingCharacters(
        in: .whitespaces.union(CharacterSet(charactersIn: ",(")))
      // "1 ounce fresh lime juice (plus lime slices for garnish)" is the juice, not a garnish.
      if garnish.isEmpty || LineAmount(garnish).amount.map(isVolume) == true { return nil }
      return LineAmount(garnish).name.isEmpty ? nil : stripCount(garnish)
    }
    return nil
  }

  private static func isVolume(_ amount: WrittenAmount) -> Bool {
    if case .measured(_, _, let unit) = amount { return unit.isVolume }
    return false
  }

  /// "1 orange peel" → "orange peel"; "Sprig of Fresh Mint" stays.
  private static func stripCount(_ text: String) -> String {
    text.replacingOccurrences(
      of: #"^\s*(\d+|a|an|one|un|une)\s+"#, with: "",
      options: [.regularExpression, .caseInsensitive])
  }

  /// "Garnish with an orange or lemon peel." → "orange or lemon peel".
  static func garnish(inStep step: String) -> String? {
    let patterns = [
      #"(?i)\bgarnish(ed)?\s+with\s+(an?\s+|the\s+)?(?<g>[^.;]+?)(\s+and\s+serve|\s+if\s+desired|[.;]|$)"#,
      // "Décorer d'un zeste d'orange.", "Garnir avec une cerise"
      #"(?i)\b(d[ée]cor(er|ez)|garni(r|ssez))\s+(avec\s+|de\s+|d['’]\s*)?(une?\s+|le\s+|la\s+|les\s+|l['’]|des\s+)?(?<g>[^.;]+?)(\s+et\s+servir|[.;]|$)"#,
    ]
    guard
      let match = patterns.lazy.compactMap({ pattern -> (NSTextCheckingResult)? in
        let regex = try? NSRegularExpression(pattern: pattern)
        return regex?.firstMatch(in: step, range: NSRange(step.startIndex..., in: step))
      }).first,
      let range = Range(match.range(withName: "g"), in: step)
    else { return nil }
    let garnish = step[range].trimmingCharacters(in: .whitespaces)
    return garnish.split(separator: " ").count <= 8 ? garnish : nil
  }

  /// "X, plus extra Y to serve" → ("X", "Y").
  static func splitServingExtra(_ raw: String) -> (String, String?) {
    let pattern =
      #"(?i)^(.+?),?\s+plus\s+(?:extra|more|an?\s+extra)?\s*(.+?)\s+(?:to|for)\s+(?:serve|serving|garnish)\b.*$"#
    guard let regex = try? NSRegularExpression(pattern: pattern),
      let match = regex.firstMatch(in: raw, range: NSRange(raw.startIndex..., in: raw)),
      let line = Range(match.range(at: 1), in: raw), let extra = Range(match.range(at: 2), in: raw)
    else { return (raw, nil) }
    let ingredient = String(raw[line])
    var garnish = String(raw[extra])
    // "mint leaves, plus extra sprig to serve": a sprig of what's before it.
    if LineAmount(garnish).name.isEmpty {
      let plants = ["mint", "basil", "rosemary", "thyme", "sage", "lime", "lemon", "orange"]
      guard let plant = IngredientMatcher.words(ingredient).first(where: plants.contains) else {
        return (ingredient, nil)
      }
      garnish = "\(plant) \(garnish)"
    }
    return (ingredient, garnish)
  }

  /// Lines whose amount `normalized` estimates ("juice of 1 lime").
  static func isEstimate(_ raw: String) -> Bool {
    raw.range(of: #"(?i)\bjuice\s+(of|from)\s"#, options: .regularExpression) != nil
      || raw.range(
        of: #"(?i)^\s*(le\s+)?jus\s+(de|d['’])\s*(un|une|\d)"#, options: .regularExpression)
        != nil
  }

  /// Juice a fruit gives, roughly, in ml.
  private static let juicePerFruit: [String: Double] = [
    "lime": 30, "lemon": 30, "orange": 75, "grapefruit": 150,
  ]

  /// Web spellings the free-text reader doesn't expect.
  static func normalized(_ raw: String) -> String {
    var text = HTMLDocument.collapse(raw).replacingOccurrences(of: "⁄", with: "/")
    // "1-ounce gin", "2-oz."
    text = text.replacingOccurrences(
      of: #"(\d)\s*-\s*(ounces?|oz|ml|cl|dash(es)?|teaspoons?|tablespoons?)\b"#, with: "$1 $2",
      options: [.regularExpression, .caseInsensitive])
    // "30ml / 1 oz lime juice", "1 oz (30 ml) gin": keep the first measure.
    let measure = #"\d+(?:[.,/]\d+)?(?:\s+\d/\d)?\s*(?:ml|cl|fl\.?\s*oz|oz|ounces?)\.?"#
    text = text.replacingOccurrences(
      of: "^(\\s*\(measure))\\s*(?:/|\\(|\\|)\\s*\(measure)\\s*\\)?", with: "$1 ",
      options: [.regularExpression, .caseInsensitive])
    // "1/2 cup (125ml) club soda": the metric one.
    text = text.replacingOccurrences(
      of: #"^\s*[\d/ .½¼¾]+\s*cups?\s*\(\s*(\d+)\s*ml\s*\)"#, with: "$1 ml",
      options: [.regularExpression, .caseInsensitive])
    // "1/2 cup club soda" (240 ml to the cup).
    if let match = text.firstMatch(of: /(?i)^\s*([\d\/ .½¼¾⅓⅔]+?)\s*cups?\b\s*(?:of\s+)?(.+)$/),
      case .bare(let cups, _)? = LineAmount("\(match.1) lime").amount
    {
      text = "\(RecipeFormatting.plainNumber(cups * 240)) ml \(match.2)"
    }
    // "10g caster sugar": we have no weights, so it's kept beside the name, never read as ml.
    text = text.replacingOccurrences(
      of: #"^\s*(\d+(?:[.,]\d+)?)\s*(?:g|grams?|grammes?)\s+(?:of\s+|de\s+|d['’])?(.+)$"#,
      with: "$2 ($1 grams)", options: [.regularExpression, .caseInsensitive])
    // "le jus d'un citron vert" → "30 ml jus de citron vert (jus d'un citron vert)": an estimate.
    if let match = text.firstMatch(
      of:
        /(?i)^\s*(?:le\s+)?jus\s+(?:de|d['’])\s*(un|une|\d+|½)\s+(citrons?\s+verts?|citrons?|oranges?|pamplemousses?)\b(.*)$/
    ) {
      let count: Double =
        switch match.1.lowercased() {
        case "un", "une": 1
        case "½": 0.5
        default: Double(match.1) ?? 1
        }
      let fruit = match.2.lowercased()
      let perFruit: Double =
        fruit.hasPrefix("orange") ? 75 : fruit.hasPrefix("pamplemousse") ? 150 : 30
      let singular = fruit.replacingOccurrences(of: "s ", with: " ").replacingOccurrences(
        of: #"s$"#, with: "", options: .regularExpression)
      text =
        "\(RecipeFormatting.plainNumber(count * perFruit)) ml jus de \(singular) (\(text.trimmingCharacters(in: .whitespaces)))"
    }
    // "1 lime, cut into wedges": the fruit. The free-text reader takes "1 lime" beside ounces for
    // an ounce of juice, which is right for a scribbled note and wrong for a printed list.
    text = text.replacingOccurrences(
      of:
        #"^(\s*\d+(?:\s+\d/\d)?)\s+((?:fresh\s+)?(?:lime|lemon|orange|grapefruit)s?)(?=\s*(?:,|\(|$))"#,
      with: "$1 whole $2", options: [.regularExpression, .caseInsensitive])
    // "6 pcs mint sprigs"
    text = text.replacingOccurrences(
      of: #"^(\s*\d+)\s+pcs?\.?\s+"#, with: "$1 ", options: [.regularExpression, .caseInsensitive])
    // "(, fresh)", "((I use Bicardi, Note 2))": plugin artefacts.
    text = text.replacingOccurrences(
      of: #"\(\s*,\s*"#, with: "(", options: .regularExpression
    ).replacingOccurrences(of: "((", with: "(")
      .replacingOccurrences(of: "))", with: ")")
    text = text.replacingOccurrences(
      of: #"\(\s*note\s*\d+\s*\)"#, with: "", options: [.regularExpression, .caseInsensitive])
    // "2 heaped bar spoons", "1 level teaspoon"
    text = text.replacingOccurrences(
      of: #"(?i)(\d)\s+(heaped|heaping|level|rounded|generous|scant|good)\s+"#, with: "$1 ",
      options: .regularExpression)
    // "juice of 1 lime" → "30 ml lime juice (juice of 1 lime)": an estimate, marked for review.
    if let match = text.firstMatch(
      of: /(?i)^\s*(?:the\s+)?juice\s+(?:of|from)\s+(\S+)\s+(lime|lemon|orange|grapefruit)s?\b(.*)$/
    ),
      let count = LineAmount(String(match.1) + " lime").amount.flatMap({ amount -> Double? in
        if case .bare(let value, _) = amount { return value }
        return nil
      }),
      let perFruit = juicePerFruit[match.2.lowercased()]
    {
      let fruit = match.2.lowercased()
      let ml = RecipeFormatting.plainNumber(count * perFruit)
      text =
        "\(ml) ml \(fruit) juice (juice of \(match.1) \(fruit)\(count > 1 ? "s" : ""))\(match.3)"
    }
    return HTMLDocument.collapse(text)
  }

  /// "1. Combine…", "Step 2: Shake…" → the sentence; Difford's "POUR all ingredients…" in
  /// sentence case.
  static func cleanStep(_ step: String) -> String {
    let text = step.replacingOccurrences(
      of: #"^\s*(step\s*)?\d+\s*[.):]\s*"#, with: "",
      options: [.regularExpression, .caseInsensitive])
    return unshouted(HTMLDocument.collapse(text).replacingOccurrences(of: " .", with: "."))
  }

  /// Words in capitals ("POUR", "OLD-FASHIONED GLASS") lowercased, the first one capitalized.
  static func unshouted(_ text: String) -> String {
    let words = text.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
    let shouted = words.filter {
      $0.count >= 3 && $0 == $0.uppercased() && $0.contains(where: \.isLetter)
    }
    guard !shouted.isEmpty else { return text }
    let fixed = words.map { word in
      word.count >= 3 && word == word.uppercased() && word.contains(where: \.isLetter)
        ? word.lowercased() : word
    }.joined(separator: " ")
    return RecipeAssembler.capitalized(fixed)
  }

  // MARK: Names

  /// The drink's name from a title written for search engines: "Classic Paper Plane Cocktail
  /// Recipe - Chowhound" → "Paper Plane"; "The Spirits #169: The Everyday Daiquiri" → "Everyday
  /// Daiquiri"; "Our margarita recipe is the only one you'll ever need" → "Margarita" (a known
  /// drink inside a sentence).
  static func drinkName(_ title: String, known: [String], matcher: IngredientMatcher) -> String {
    var name = HTMLDocument.collapse(title)
    // "Negroni | America's Test Kitchen", "… - Tasting Table": the site's name goes.
    for separator in [" | ", " – ", " — ", " - ", " · "] {
      if let range = name.range(of: separator) { name = String(name[..<range.lowerBound]) }
    }
    // "Recette du Mojito", "La recette du Negroni"
    name = name.replacingOccurrences(
      of:
        #"(?i)^\s*(la\s+)?recette\s+(du\s+|de\s+la\s+|de\s+l['’]|des\s+|de\s+|d['’])?(cocktail\s+)?"#,
      with: "", options: .regularExpression)
    // "Mojito : la recette", "Negroni, la vraie recette"
    name = name.replacingOccurrences(
      of: #"(?i)\s*[:,]\s*(la\s+|notre\s+|une\s+)?(vraie\s+|meilleure\s+)?recette.*$"#, with: "",
      options: .regularExpression)
    // "The Spirits #169: The Everyday Daiquiri", "Recipe: Negroni"
    if let colon = name.firstIndex(of: ":") {
      let head = name[..<colon].lowercased()
      if head.contains("#") || head.contains(where: \.isNumber) || head.hasSuffix("recipe")
        || head.hasSuffix("recette")
      {
        name = String(name[name.index(after: colon)...])
      } else {
        // "The Paper Plane: an Uncomplicated Cocktail to Add to Your Arsenal"
        name = String(name[..<colon])
      }
    }
    name = name.trimmingCharacters(in: CharacterSet.alphanumerics.inverted.subtracting(["'", "’"]))
    var words = name.split(separator: " ").map(String.init)
    if words.count > 5,
      let drink = known.filter({ contains(words, $0) }).max(by: { $0.count < $1.count })
    {
      return drink
    }
    let leading: Set<String> = [
      "the", "a", "classic", "best", "perfect", "easy", "simple", "ultimate", "homemade",
      "how", "to", "make", "our", "my", "quick", "traditional", "original", "everyday",
      "le", "les", "notre", "mon",
    ]
    while words.count > 1,
      leading.contains(words[0].lowercased())
        || words[0].lowercased().hasSuffix("-ingredient")
    {
      words.removeFirst()
    }
    while words.count > 1, ["recipe", "recipes", "recette"].contains(words.last!.lowercased()) {
      words.removeLast()
    }
    // "Paper Plane Cocktail" → "Paper Plane", but a Champagne Cocktail keeps its name.
    if words.count > 1, words.last!.lowercased() == "cocktail",
      matcher.match(words.dropLast().joined(separator: " ")) == nil
    {
      words.removeLast()
    }
    name = words.joined(separator: " ")
    if name == name.lowercased() || name == name.uppercased() {
      name = RecipeAssembler.titleCased(name.lowercased())
    }
    return name
  }

  private static func contains(_ words: [String], _ name: String) -> Bool {
    let haystack = " " + words.map { IngredientMatcher.fold($0) }.joined(separator: " ") + " "
    let needle = IngredientMatcher.fold(name)
    return needle.count >= 4 && haystack.contains(" \(needle) ")
  }

  // MARK: Words

  static let garnishWords: Set<String> = [
    "twist", "twists", "peel", "zest", "wheel", "wheels", "wedge", "wedges", "sprig", "sprigs",
    "cherry", "cherries", "olive", "olives", "slice", "slices", "rim", "salt", "umbrella",
    // French
    "zeste", "zestes", "écorce", "rondelle", "rondelles", "quartier", "quartiers", "brin", "brins",
    "cerise", "cerises", "tranche", "tranches",
  ]

  /// Lowercased, accents dropped: for French headings and word lists.
  static func folded(_ text: String) -> String {
    text.lowercased().folding(options: .diacriticInsensitive, locale: nil)
  }

  /// A French method verb starting a line ("Verser", "Frappez"): a step, not an ingredient.
  static func isFrenchVerb(_ word: String) -> Bool {
    RecipeSketch.frenchMethodVerbs.contains(folded(word))
  }

  static let methodVerbs: Set<String> = [
    "stir", "shake", "strain", "pour", "add", "combine", "muddle", "build", "blend", "swizzle",
    "serve", "express", "rinse", "fill", "chill", "freeze", "whip", "top", "float", "layer",
    "garnish", "mix", "place", "put", "squeeze", "dissolve", "rub", "dip", "salt", "prepare",
    "select", "fine", "double", "dry", "in", "using",
  ]
}
