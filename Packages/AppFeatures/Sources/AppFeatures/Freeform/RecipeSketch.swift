import Foundation
import RecipeKit

/// What a free-text recipe says, split into parts but not normalized yet: ingredient lines as
/// written ("2oz rye"), garnishes, steps, and the method/glass/ice if a reader picked them out.
/// The on-device model fills one in (`RecipeDraftParser`); `heuristic(_:)` fills one in without
/// it. `RecipeAssembler` then turns either into a `ParsedRecipe` the same, deterministic way.
struct RecipeSketch: Equatable, Sendable {
  struct Line: Equatable, Sendable {
    /// The line as written, amount included.
    var text: String
    /// A cleaned-up ingredient name for it ("rye whiskey"), when the reader gave one.
    var nameHint: String?
  }

  var name: String?
  var ingredients: [Line] = []
  var garnishes: [String] = []
  var steps: [String] = []
  var technique: Technique?
  var glass: Glass?
  var ice: Ice?
  /// Parts the reader couldn't place.
  var notes: [String] = []

  /// Whether `source` mentions at least one of the ingredients. False means the reader made the
  /// whole recipe up.
  func isGrounded(in source: String) -> Bool {
    let source = RecipeAssembler.squash(source)
    let measures: Set<String> = [
      "oz", "ml", "cl", "tsp", "of", "and", "dash", "dashes", "de", "d", "trait", "traits",
      "cuillere", "bar", "et",
    ]
    return ingredients.contains { line in
      IngredientMatcher.words(line.text).contains { word in
        word.contains(where: \.isLetter) && !measures.contains(word) && source.contains(word)
      }
    }
  }
}

// MARK: - Heuristic reader

extension RecipeSketch {
  /// Reads scribbled text without a model: splits it into chunks (lines, commas, sentences) and
  /// sorts each into ingredient, garnish, step or note. Good for terse lists like
  /// "2oz rye, 3/4 sweet vermouth, couple dashes angostura, stir, coupe, cherry"; prose is the
  /// model's job.
  static func heuristic(_ text: String, matcher: IngredientMatcher) -> RecipeSketch {
    var sketch = RecipeSketch()
    var lines = text.components(separatedBy: .newlines)
      .map { stripListMarker($0).trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
    guard !lines.isEmpty else { return sketch }

    // "Manhattan: 2oz rye, …", "Mojito. 6-8 mint…", "Moscow mule — 2 oz vodka…", or a first
    // line that is only a name.
    if lines.count > 1, looksLikeName(lines[0], matcher: matcher) {
      sketch.name = lines.removeFirst()
    } else if let regex = try? NSRegularExpression(pattern: #"^(.+?)(:|\.|\s[—–-])\s+(.+)$"#),
      let match = regex.firstMatch(
        in: lines[0], range: NSRange(lines[0].startIndex..., in: lines[0])),
      let headRange = Range(match.range(at: 1), in: lines[0]),
      let tailRange = Range(match.range(at: 3), in: lines[0])
    {
      let head = lines[0][headRange].trimmingCharacters(in: .whitespaces)
      if looksLikeName(head, matcher: matcher) {
        sketch.name = head
        lines[0] = String(lines[0][tailRange])
      }
    }
    // "Espresso martini 50ml vodka 30ml espresso": a name run into the first amount.
    if sketch.name == nil, let first = lines.first,
      let start = first.range(
        of: Self.amountStart, options: [.regularExpression, .caseInsensitive]),
      start.lowerBound > first.startIndex
    {
      let head = first[..<start.lowerBound].trimmingCharacters(in: .whitespaces)
      if looksLikeName(head, matcher: matcher) {
        sketch.name = head
        lines[0] = String(first[start.lowerBound...])
      }
    }

    for line in lines {
      for chunk in chunks(line, matcher: matcher) {
        sketch.read(chunk, matcher: matcher)
      }
    }
    return sketch
  }

  private mutating func read(_ chunk: String, matcher: IngredientMatcher) {
    let lower = chunk.lowercased().replacingOccurrences(of: "’", with: "'")
    if let garnish = Self.garnishPhrase(lower) {
      garnishes += Self.splitList(garnish)
      return
    }
    let line = LineAmount(chunk)
    let startsWithVerb = Self.startsWithMethodVerb(lower)
    let folded = KeywordReader.words(lower).first ?? ""
    let tops =
      lower.hasPrefix("top") || lower.hasPrefix("fill") || folded.hasPrefix("complet")
      || folded.hasPrefix("allong")
    if line.amount != nil, !line.name.isEmpty, line.name.split(separator: " ").count <= 5,
      !startsWithVerb || tops
    {
      // "3 coffee beans", "2 cherries": counted garnishes, not ingredients. So is a "rondelle
      // d'orange" with no number.
      if Self.isCountedGarnish(line) || Self.isUncountedCut(line, chunk) {
        garnishes.append(chunk)
      } else {
        ingredients.append(Line(text: chunk))
      }
      return
    }
    if Self.isOnlyKeywords(lower) { return }  // "stir", "coupe", "over ice", "served up"
    if startsWithVerb || Self.mentionsMethodVerb(lower) {
      steps.append(Self.sentence(chunk))
      return
    }
    if Self.isGarnishWord(lower) {
      garnishes += Self.splitList(chunk)
      return
    }
    if lower.split(separator: " ").count <= 4, matcher.match(LineAmount.cleanName(lower)) != nil {
      ingredients.append(Line(text: chunk))
      return
    }
    notes.append(chunk)
  }

  /// Splits a line at sentence ends, semicolons and commas. A comma part that is only an amount
  /// ("rye, 2 oz") or only a qualifier ("lime juice, fresh") stays with the part before it.
  static func chunks(_ line: String, matcher: IngredientMatcher) -> [String] {
    // "50ml vodka 30ml espresso": a break before every amount after the first.
    let line = line.replacingOccurrences(
      of: #"(?<=[a-z])\s+(?="# + amountStart.dropFirst(2) + ")", with: ", ",
      options: [.regularExpression, .caseInsensitive])
    let sentences = line.replacingOccurrences(
      of: #"(?<!\d)\.(\s+|$)|;|\bthen\b|\bpuis\b"#, with: "\u{1}",
      options: [.regularExpression, .caseInsensitive]
    )
    // The decimal comma ("4,5 cl") isn't a break.
    .replacingOccurrences(of: #"(?<=\d),(?=\d)"#, with: "\u{2}", options: .regularExpression)
    var result: [String] = []
    for sentence in sentences.split(separator: "\u{1}") {
      var parts: [String] = []
      for part in sentence.split(separator: ",").map({
        $0.replacingOccurrences(of: "\u{2}", with: ",").trimmingCharacters(in: .whitespaces)
      })
      where !part.isEmpty {
        if let previous = parts.last, attaches(part, to: previous, matcher: matcher) {
          parts[parts.count - 1] = previous + ", " + part
        } else {
          parts.append(part)
        }
      }
      result += parts
    }
    return result.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
  }

  private static func attaches(_ part: String, to previous: String, matcher: IngredientMatcher)
    -> Bool
  {
    let lower = part.lowercased()
    let previousLine = LineAmount(previous)
    // "rye, 2 oz": an amount with no name, after a name with no amount.
    let amountOnly = LineAmount(part)
    if amountOnly.amount != nil, amountOnly.name.isEmpty, previousLine.amount == nil {
      return true
    }
    // "lime juice, freshly squeezed": a qualifier after an ingredient line.
    guard previousLine.amount != nil, !previousLine.name.isEmpty else { return false }
    return qualifiers.contains { lower.hasPrefix($0) }
  }

  /// The start of a written amount with a unit: "50ml", "1 1/2 oz", "2 parts", "3 dashes".
  static let amountStart =
    #"\b\d+([.,/]\d+)?(\s\d/\d)?\s?(ml|oz|cl|ounces?|parts?|dash(es)?|drops?|tsp|tbsp|barspoons?|bsp|traits?|gouttes?|cuill[eè]res?)\b"#

  private static let qualifiers = [
    "fresh", "chilled", "cold", "homemade", "strained", "cut", "muddled", "preferably", "ideally",
    "or ", "plus more", "about", "roughly", "frais", "fraîche", "fraîchement", "pressé", "maison",
    "ou ", "environ", "de préférence", "idéalement", "bien frais", "filtré", "coupé",
  ]

  // MARK: Chunk kinds

  /// "garnish with a cherry", "garnish: orange twist", "cherry to garnish", "cherry for garnish".
  private static func garnishPhrase(_ lower: String) -> String? {
    let patterns: [(String, Int)] = [
      (#"^garnish(ed)?\s*(with|w/|:)?\s*(.+)$"#, 3),
      (#"^(.+?)\s*,?\s*(for|to|as)\s+(a\s+)?garnish$"#, 1),
      // "décorer d'un zeste d'orange", "décoration : cerise", "garnir avec une olive"
      (
        #"^(d[ée]cor(er|ez|ation|é|ée)?|garni(r|ssez|ture)?)\s*(avec|de|d'|du|des|:)?\s*(une?\s+|le\s+|la\s+|les\s+|l')?(.+)$"#,
        6
      ),
      // "zeste de citron pour décorer", "une cerise en décoration"
      (#"^(.+?)\s*,?\s*(pour\s+(la\s+)?d[ée]cor(er|ation)|en\s+d[ée]coration)$"#, 1),
    ]
    for (pattern, group) in patterns {
      guard let regex = try? NSRegularExpression(pattern: pattern),
        let match = regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)),
        let range = Range(match.range(at: group), in: lower)
      else { continue }
      let object = String(lower[range]).trimmingCharacters(in: .whitespaces)
      if !object.isEmpty { return object }
    }
    return nil
  }

  /// "a lime wheel and a mint sprig" → ["lime wheel", "mint sprig"].
  static func splitList(_ text: String) -> [String] {
    text.replacingOccurrences(of: " & ", with: " and ").replacingOccurrences(
      of: " et ", with: " and "
    )
    .components(separatedBy: " and ")
    .flatMap { $0.split(separator: ",") }
    .map { LineAmount.cleanName(String($0).trimmingCharacters(in: .whitespaces)) }
    .filter { !$0.isEmpty }
  }

  private static let methodVerbs = [
    "stir", "shake", "strain", "pour", "add", "combine", "muddle", "build", "blend", "swizzle",
    "serve", "express", "rinse", "fill", "chill", "dry shake", "double strain", "fine strain",
    "whip", "top", "float", "layer", "garnish", "mix", "place", "put", "discard", "squeeze",
    "dissolve", "stirred", "shaken", "built", "blended",
  ]

  /// French method verbs (#247), folded, infinitive and imperative: "frapper", "filtrez".
  static let frenchMethodVerbs: Set<String> = {
    let stems = [
      "frapp", "secou", "remu", "melang", "vers", "filtr", "complet", "pil", "ecras", "decor",
      "rinc", "ajout", "mix", "press", "agit", "transvas", "exprim", "givr", "flott", "depos",
      "dispos", "plac", "chauff", "rechauff", "vid", "jet", "incorpor", "allong", "shak",
    ]
    var verbs = Set(stems.flatMap { [$0 + "er", $0 + "ez"] })
    verbs.formUnion([
      "servir", "servez", "remplir", "remplissez", "garnir", "garnissez", "construire",
      "construisez", "refroidir", "refroidissez", "rafraichir", "double", "laisser", "faire",
    ])
    return verbs
  }()

  /// The ones that say the drink is being mixed, wherever they are in a sentence.
  private static let frenchMixingVerbs: Set<String> = [
    "frapper", "frappez", "secouer", "secouez", "remuer", "remuez", "filtrer", "filtrez",
    "verser", "versez", "piler", "pilez", "mixer", "mixez", "melanger", "melangez", "shaker",
  ]

  private static func startsWithMethodVerb(_ lower: String) -> Bool {
    let first = lower.split(separator: " ").first.map(String.init) ?? ""
    return methodVerbs.contains(first) || methodVerbs.contains { lower.hasPrefix($0 + " ") }
      || frenchMethodVerbs.contains(KeywordReader.words(first).first ?? "")
  }

  private static func mentionsMethodVerb(_ lower: String) -> Bool {
    let words = Set(lower.split(whereSeparator: { !$0.isLetter }).map(String.init))
    return !words.isDisjoint(with: ["stir", "shake", "strain", "pour", "muddle", "blend"])
      || !Set(KeywordReader.words(lower)).isDisjoint(with: frenchMixingVerbs)
  }

  /// Chunks that only say the method, glass or ice: they set those fields and aren't steps.
  private static func isOnlyKeywords(_ lower: String) -> Bool {
    var lower = " " + KeywordReader.words(lower).joined(separator: " ") + " "
    // Multi-word glass names count as one keyword; their words alone ("old fashioned") don't.
    for phrase in KeywordReader.glassWords.flatMap(\.words) where phrase.contains(" ") {
      lower = lower.replacingOccurrences(of: " \(phrase) ", with: " glass ")
    }
    let words = KeywordReader.words(lower).filter { $0 != "," }
    guard !words.isEmpty, words.count <= 5 else { return false }
    let filler: Set<String> = [
      "a", "an", "the", "in", "into", "over", "on", "with", "and", "&", "served", "serve", "it",
      "glass", "ice", "fresh", "big", "large", "one", "hard", "well", "chilled", "briefly",
      "straight", "neat", "no", "up", "cold", "lots", "of", "cube", "cubes", "until",
      // French
      "au", "dans", "sur", "de", "d", "du", "des", "la", "le", "les", "l", "un", "une", "avec",
      "et", "servi", "servir", "verre", "glace", "glacons", "glacon", "gros", "grand", "bien",
      "froid", "refroidi", "sans", "en",
    ]
    let keywords: Set<String> = Set(
      KeywordReader.techniqueWords.flatMap(\.words)
        + KeywordReader.glassWords.flatMap(\.words).filter { !$0.contains(" ") }
        + ["crushed", "pebble", "cracked", "rocks", "glass", "pilee", "concassee"])
    let iceWords: Set<String> = ["up", "ice", "cube", "cubes", "glace", "glacons", "glacon"]
    return words.allSatisfy { filler.contains($0) || keywords.contains($0) }
      && words.contains { keywords.contains($0) || iceWords.contains($0) }
  }

  private static let garnishWords: Set<String> = [
    "cherry", "cherries", "twist", "peel", "zest", "wheel", "olive", "olives", "sprig", "nutmeg",
    "slice",
    "cinnamon", "wedge", "umbrella", "flag", "skewer", "rim", "rimmed", "onion", "cucumber",
    "basil", "mint", "beans",
    // French, folded
    "cerise", "cerises", "zeste", "zestes", "ecorce", "rondelle", "rondelles", "brin", "brins",
    "quartier", "quartiers", "tranche", "muscade", "cannelle", "oignon", "concombre", "basilic",
    "menthe", "grains", "decoration",
  ]

  private static func isCountedGarnish(_ line: LineAmount) -> Bool {
    switch line.amount {
    case .bare?, .measured(_, _, .piece)?, .measured(_, _, .slice)?, .measured(_, _, .wedge)?:
      let words = KeywordReader.words(line.name)
      let garnishes: Set<String> = [
        "cherry", "cherries", "twist", "peel", "zest", "wheel", "olive", "olives", "beans", "bean",
        "onion", "onions", "nutmeg", "cerise", "cerises", "zeste", "zestes", "ecorce", "grains",
        "oignon", "oignons", "muscade",
      ]
      return words.contains { garnishes.contains($0) }
    default:
      return false
    }
  }

  /// "rondelle d'orange", "quartier de citron vert", "brin de menthe": a cut named without a
  /// count, read as one of it, goes on the glass.
  private static func isUncountedCut(_ line: LineAmount, _ chunk: String) -> Bool {
    guard !chunk.contains(where: \.isNumber),
      case .measured(1, nil, let unit)? = line.amount, [.slice, .wedge, .sprig].contains(unit)
    else { return false }
    let first = KeywordReader.words(chunk).first ?? ""
    return ["rondelle", "quartier", "brin", "tranche", "slice", "wedge", "sprig", "wheel"]
      .contains(first)
  }

  private static func isGarnishWord(_ lower: String) -> Bool {
    let words = KeywordReader.words(lower).filter { $0 != "," }
    return words.count <= 5 && words.contains { garnishWords.contains($0) }
  }

  private static func looksLikeName(_ text: String, matcher: IngredientMatcher) -> Bool {
    let lower = text.lowercased()
    let words = lower.split(separator: " ")
    // "French 75" is a name; "75 ml" isn't.
    let amount = LineAmount(text).amount
    let numberIsPartOfName: Bool =
      if case .bare? = amount { !(lower.first?.isNumber ?? true) } else { amount == nil }
    return !words.isEmpty && words.count <= 6 && numberIsPartOfName
      && !text.contains(",") && !startsWithMethodVerb(lower) && !isOnlyKeywords(lower)
      && garnishPhrase(lower) == nil && matcher.match(text) == nil
      && !isGarnishWord(lower)
  }

  private static func stripListMarker(_ line: String) -> String {
    line.replacingOccurrences(
      of: #"^\s*([-•*–]|\d+[.)])\s+"#, with: "", options: .regularExpression)
  }

  /// "stir 30 seconds" → "Stir 30 seconds."
  static func sentence(_ text: String) -> String {
    var text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let first = text.first else { return text }
    text.replaceSubrange(text.startIndex...text.startIndex, with: String(first).uppercased())
    if let last = text.last, !".!?".contains(last) { text += "." }
    return text
  }
}

// MARK: - Keywords

/// The method, glass and ice a text states in so many words ("stirred", "coupe", "over ice").
/// Deterministic, so what the text says always wins over what a model guesses.
enum KeywordReader {
  /// Folded words. French ones (#247) alongside: "frapper", "remuer", "verre à mélange"…
  static let techniqueWords: [(words: [String], technique: Technique)] = [
    // Not "mixer": in English, that's the soda.
    (["blend", "blended", "blender", "frozen", "mixez", "mixe", "mixeur"], .blend),
    (["swizzle", "swizzled"], .swizzle),
    (
      [
        "shake", "shaken", "shaking", "shaker", "frapper", "frappez", "frappe", "secouer",
        "secouez", "secoue", "shakez",
      ], .shake
    ),
    (
      [
        // Not "mélange": "verser le mélange" pours what was shaken.
        "stir", "stirred", "stirring", "remuer", "remuez", "remue", "melanger", "melangez",
      ], .stir
    ),
    (["muddle", "muddled", "muddling", "piler", "pilez", "ecraser", "ecrasez"], .muddle),
    (["build", "built", "construire", "construit", "construisez"], .build),
  ]

  static let glassWords: [(words: [String], glass: Glass)] = [
    (["julep cup", "julep tin", "timbale a julep"], .julepCup),
    (["copper mug", "mule mug", "mug en cuivre", "tasse en cuivre"], .copperMug),
    (["tiki mug", "tiki glass", "mug tiki", "verre tiki"], .tiki),
    (["hurricane"], .hurricane),
    (["irish coffee glass", "toddy glass", "verre a irish coffee"], .irishCoffee),
    (["double rocks", "double old fashioned", "dof"], .doubleRocks),
    (["rocks glass", "old fashioned glass", "lowball", "tumbler", "rocks", "verre bas"], .rocks),
    (["highball", "collins", "tall glass", "verre haut", "verre long"], .highball),
    (["flute", "champagne glass", "flute a champagne"], .flute),
    (["wine glass", "verre a vin"], .wine),
    (["goblet", "verre a pied"], .goblet),
    (["copo", "copa"], .copo),
    (["clay cup", "clay"], .clayCup),
    (
      [
        "coupe", "coupette", "martini glass", "cocktail glass", "nick and nora", "nick & nora",
        "verre a cocktail", "verre a martini",
      ],
      .cocktail
    ),
  ]

  static func technique(in text: String) -> Technique? {
    let words = Set(words(text))
    if let found = techniqueWords.first(where: { !words.isDisjoint(with: $0.words) }) {
      return found.technique
    }
    let padded = " " + self.words(text).joined(separator: " ") + " "
    if padded.contains(" verre a melange ") { return .stir }
    // "Mixer avec de la glace": the French verb starts its sentence; elsewhere "mixer" is soda.
    let sentenceStarts = text.lowercased().split(whereSeparator: { ".,;:\n".contains($0) })
      .compactMap { self.words(String($0)).first }
    return sentenceStarts.contains("mixer") ? .blend : nil
  }

  static func glass(in text: String) -> Glass? {
    let padded = " " + words(text).joined(separator: " ") + " "
    // "coupé" (cut) folds to "coupe": it's the glass only as written without the accent.
    let accented =
      " " + text.lowercased().split(whereSeparator: { !$0.isLetter }).joined(separator: " ") + " "
    return glassWords.first { entry in
      entry.words.contains { word in
        padded.contains(" \(word) ") && (word != "coupe" || accented.contains(" coupe "))
      }
    }?.glass
  }

  static func ice(in text: String) -> Ice? {
    let padded = " " + words(text).joined(separator: " ") + " "
    func has(_ pattern: String) -> Bool {
      padded.range(of: pattern, options: .regularExpression) != nil
    }
    if has(#" crushed "#) || has(#" (glace|glacons) pilee?s? "#) { return .crushed }
    if has(#" pebble "#) { return .pebble }
    if has(#" cracked "#) || has(#" (glace|glacons) concassee?s? "#) { return .cracked }
    if has(
      #" (over|on|onto)( (a|an|the|fresh|new|big|large|one|lots of|plenty of|some))* (ice|cubes?|rocks) "#
    )
      || has(#" (big|large|king|single) (ice )?cube "#) || has(#" fresh ice "#)
      // French: "sur glace", "sur de la glace", "sur glaçons", "un gros glaçon"
      || has(
        #" (sur|avec)( (de|la|l|des|du|un|une|gros|grand|glace|nouveaux|nouvelle|fraiche))* (glace|glacons?) "#
      )
      || has(#" (gros|grand) (cube de glace|glacon) "#)
    {
      return .cubes
    }
    if has(#" (served|straight) up "#) || has(#" no ice "#) || has(#" neat "#)
      || has(#" , up "#) || padded == " up " || has(#" sans glace "#)
    {
      return Ice.none  // not `.none`: in an `Ice?` that's nil, "no ice stated"
    }
    return nil
  }

  /// Lowercased words, keeping "&" and turning other punctuation into spaces.
  static func words(_ text: String) -> [String] {
    text.lowercased().folding(options: .diacriticInsensitive, locale: nil)
      .replacingOccurrences(of: "&", with: " & ")
      .replacingOccurrences(of: ",", with: " , ")
      .split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "&" && $0 != "," })
      .map(String.init)
  }
}
