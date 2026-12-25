import Foundation
import RecipeKit

/// Turns a `RecipeSketch` into a `ParsedRecipe`, deterministically: amounts read from each line
/// as written (fractions, "half an ounce", "couple dashes", "top with"), bare numbers given the
/// recipe's unit, volumes converted to `volumeUnit`, names matched to the catalog, and the method,
/// glass and ice the text states in words preferred over the sketch's. Anything guessed is marked
/// uncertain; anything left over goes to notes.
struct RecipeAssembler: Sendable {
  var matcher: IngredientMatcher
  /// Volumes are converted to this (ml or oz). Spoons and counts are kept as written.
  var volumeUnit: MeasureUnit = .ml

  func assemble(_ sketch: RecipeSketch, source: String) -> ParsedRecipe {
    var uncertain = Set<ParsedRecipe.Field>()
    var notes = sketch.notes
    let foldedSource = Self.squash(source)

    // Ingredients
    var lines: [(line: LineAmount, hint: String?, grounded: Bool)] = []
    for entry in sketch.ingredients {
      let line = LineAmount(entry.text)
      if line.name.isEmpty && (entry.nameHint ?? "").isEmpty {
        notes.append(entry.text)
        continue
      }
      lines.append((line, entry.nameHint, foldedSource.contains(Self.squash(entry.text))))
    }
    let context = contextUnit(lines.map(\.line))
    var ingredients: [ParsedIngredient] = []
    for (line, hint, grounded) in lines {
      var isUncertain = line.isUncertain || !grounded
      let (amount, amountGuessed) = resolve(line.amount, name: line.name, context: context)
      isUncertain = isUncertain || amountGuessed || amount == nil
      let poured: Bool =
        switch amount {
        case .measured(let measure)?: measure.unit.isVolume
        case .approximate?: true
        case nil: false
        }
      let (name, itemID, nameGuessed) = resolveName(
        written: line.name, hint: hint, isVolume: poured)
      isUncertain = isUncertain || nameGuessed
      if isUncertain { uncertain.insert(.ingredient(ingredients.count)) }
      ingredients.append(
        ParsedIngredient(
          name: name, amount: amount, catalogItemID: itemID, isOptional: line.isOptional,
          note: line.note))
    }

    // Garnishes: free text is fine; only made-up ones are flagged.
    var garnishes: [ParsedIngredient] = []
    for text in sketch.garnishes {
      var line = LineAmount(text)
      // "rondelle d'orange", "slice of orange": the cut is part of the garnish's name, not a count.
      if !text.contains(where: \.isNumber),
        case .measured(1, nil, let unit)? = line.amount, [.slice, .wedge, .sprig].contains(unit)
      {
        line.amount = nil
        line.name = LineAmount.cleanName(
          LineAmount.prepare(text).replacingOccurrences(
            of: #"\(.*\)"#, with: "", options: .regularExpression))
      }
      guard !line.name.isEmpty else { continue }
      let match = matcher.match(line.name)
      let name = match.map { Self.sameWords($0.matchedName, line.name) ? $0.name : nil } ?? nil
      let count: Amount? =
        if case .bare(let value, let upTo)? = line.amount {
          .measured(Measure(value, upTo: upTo, .piece))
        } else { resolve(line.amount, name: line.name, context: context).0 }
      if !foldedSource.contains(Self.squash(line.name)) {
        uncertain.insert(.garnish(garnishes.count))
      }
      garnishes.append(
        ParsedIngredient(
          name: name ?? Self.capitalized(line.name), amount: count,
          catalogItemID: match?.catalogItemID, isOptional: line.isOptional, note: line.note))
    }

    // Method, glass, ice: the text's own words, then the sketch, then a default.
    let hasTopUp = ingredients.contains { $0.amount == .approximate(.topUp) }
    let technique: Technique
    if let stated = KeywordReader.technique(in: source) {
      technique = stated
    } else {
      uncertain.insert(.technique)
      technique = sketch.technique ?? defaultTechnique(ingredients, hasTopUp: hasTopUp)
    }
    let statedIce = KeywordReader.ice(in: source)
    let glass: Glass
    if let stated = KeywordReader.glass(in: source) {
      glass = stated
    } else {
      uncertain.insert(.glass)
      glass = sketch.glass ?? defaultGlass(technique, ice: statedIce, hasTopUp: hasTopUp)
    }
    let ice: Ice
    if let statedIce {
      ice = statedIce
    } else if glass == .cocktail || glass == .flute {
      ice = .none  // served up, whatever the sketch says
    } else {
      uncertain.insert(.ice)
      ice = sketch.ice ?? defaultIce(glass, technique: technique)
    }

    // Steps
    var steps = sketch.steps.map(RecipeSketch.sentence).filter { $0.count > 1 }
    if steps.isEmpty {
      steps = Self.defaultSteps(
        technique: technique, glass: glass, ice: ice, ingredients: ingredients,
        garnishes: garnishes)
      uncertain.insert(.steps)
    }

    // Name
    let name = (sketch.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    if name.isEmpty || !foldedSource.contains(Self.squash(name)) { uncertain.insert(.name) }

    notes += uncovered(source, by: sketch).filter { !notes.contains($0) }
    return ParsedRecipe(
      name: name.isEmpty ? "" : Self.titleCased(name), ingredients: ingredients,
      garnishes: garnishes, steps: steps, technique: technique, glass: glass, ice: ice,
      uncertain: uncertain, notes: notes, sourceText: source)
  }

  // MARK: Amounts

  /// The unit bare numbers are in: whatever volume unit the other lines use most.
  private func contextUnit(_ lines: [LineAmount]) -> MeasureUnit? {
    var oz = 0
    var ml = 0
    for line in lines {
      guard case .measured(_, _, let unit)? = line.amount else { continue }
      if unit == .oz { oz += 1 } else if unit == .ml { ml += 1 }
    }
    if oz == 0 && ml == 0 { return nil }
    return oz >= ml ? .oz : .ml
  }

  /// The final amount, and whether its unit was a guess.
  private func resolve(_ written: WrittenAmount?, name: String, context: MeasureUnit?)
    -> (Amount?, Bool)
  {
    switch written {
    case nil:
      return (nil, false)
    case .approximate(let approx, let unit):
      return (.approximate(approx, unit: unit), false)
    case .measured(let value, let upTo, let unit):
      return (.measured(convert(Measure(value, upTo: upTo, unit))), false)
    case .bare(let value, let upTo):
      // "¾ lime" next to ounces is lime juice; "1 lime" on its own is a lime.
      let citrus = Self.isCitrus(name) && (context != nil || value != value.rounded())
      if Self.isCounted(name) && !citrus {
        return (.measured(Measure(value, upTo: upTo, .piece)), false)
      }
      let unit = context ?? (value <= 4 ? .oz : .ml)
      return (.measured(convert(Measure(value, upTo: upTo, unit))), context == nil)
    }
  }

  private func convert(_ measure: Measure) -> Measure {
    guard measure.unit == .oz || measure.unit == .ml, measure.unit != volumeUnit,
      var converted = measure.converted(to: volumeUnit)
    else { return measure }
    if volumeUnit == .ml {
      // 1/3 oz = 10 ml, 3/4 oz = 22.5 ml: keep halves, drop float noise.
      converted.value = (converted.value * 2).rounded() / 2
      converted.upTo = converted.upTo.map { ($0 * 2).rounded() / 2 }
    }
    return converted
  }

  private static func isCitrus(_ name: String) -> Bool {
    let words = IngredientMatcher.words(name)
    return words.count == 1 && ["lime", "lemon", "orange", "grapefruit"].contains(words[0])
      || frenchCitrus.contains(words.joined(separator: " "))
  }

  /// "citron vert" poured by volume is its juice, like "lime".
  private static let frenchCitrus: Set<String> = [
    "citron", "citron vert", "orange", "pamplemousse", "citrons", "citrons verts",
  ]

  /// Things counted rather than poured: "1 egg white", "2 strawberries", "3 cherries".
  private static func isCounted(_ name: String) -> Bool {
    let words = IngredientMatcher.words(name)
    let counted: Set<String> = [
      "egg", "eggs", "white", "yolk", "strawberry", "strawberries", "raspberries", "blackberries",
      "cherry", "cherries", "olive", "olives", "lime", "limes", "lemon", "lemons", "orange",
      "kumquat", "cube", "cubes", "leaf", "leaves", "sprig", "sprigs", "bean", "beans", "clove",
      "cloves", "pod", "pods", "slice", "slices", "wedge", "wedges", "grape", "grapes",
      // French
      "oeuf", "oeufs", "blanc", "blancs", "jaune", "jaunes", "fraise", "fraises", "framboises",
      "mures", "cerise", "cerises", "citron", "citrons", "feuille", "feuilles", "brin", "brins",
      "rondelle", "rondelles", "quartier", "quartiers", "morceau", "morceaux", "grain", "grains",
      "clou", "clous", "raisin", "raisins",
    ]
    let poured: Set<String> = [
      "juice", "syrup", "liqueur", "cream", "water", "puree", "brandy", "jus", "sirop", "creme",
      "eau",
    ]
    return words.contains { counted.contains($0) } && !words.contains { poured.contains($0) }
  }

  // MARK: Names

  /// The catalog name when one fits, else the line's own words. A citrus fruit poured by volume
  /// is its juice ("¾ oz lime" → Fresh lime juice).
  private func resolveName(written: String, hint: String?, isVolume: Bool)
    -> (String, String?, Bool)
  {
    var candidates = [hint, written].compactMap { $0 }.filter { !$0.isEmpty }
    if isVolume {
      candidates = candidates.map { text in
        let words = IngredientMatcher.words(text)
        let citrus = ["lime", "lemon", "orange", "grapefruit", "limes", "lemons"]
        if words.count == 1 && citrus.contains(words[0]) { return text + " juice" }
        // "2 cl de citron vert" → jus de citron vert
        if Self.frenchCitrus.contains(words.joined(separator: " ")) { return "jus de " + text }
        return text
      }
    }
    for candidate in candidates {
      if let match = matcher.match(candidate) {
        return (match.name, match.catalogItemID, match.isAmbiguous)
      }
    }
    return (Self.capitalized(candidates.first ?? written), nil, true)
  }

  // MARK: Defaults

  private func defaultTechnique(_ ingredients: [ParsedIngredient], hasTopUp: Bool) -> Technique {
    let names = ingredients.map { $0.name.lowercased() }.joined(separator: " ")
    let shaken = ["juice", "egg", "cream", "syrup", "puree", "milk", "aquafaba"]
    if hasTopUp { return .build }
    return shaken.contains { names.contains($0) } ? .shake : .stir
  }

  private func defaultGlass(_ technique: Technique, ice: Ice?, hasTopUp: Bool) -> Glass {
    if hasTopUp { return .highball }
    switch technique {
    case .shake, .stir: return ice == nil || ice == Ice.none ? .cocktail : .rocks
    case .build, .muddle: return .rocks
    case .blend: return .copo
    case .swizzle: return .highball
    }
  }

  private func defaultIce(_ glass: Glass, technique: Technique) -> Ice {
    switch glass {
    case .cocktail, .flute, .wine, .irishCoffee: .none
    case .julepCup, .tiki, .copo, .hurricane: .crushed
    default: technique == .swizzle || technique == .blend ? .crushed : .cubes
    }
  }

  /// Plain steps for a recipe that gave none, so the editor isn't empty. Always marked uncertain.
  static func defaultSteps(
    technique: Technique, glass: Glass, ice: Ice, ingredients: [ParsedIngredient],
    garnishes: [ParsedIngredient]
  ) -> [String] {
    let glassName = RecipeDetailText.glass(glass).lowercased()
      .replacingOccurrences(of: "rocks", with: "rocks glass")
      .replacingOccurrences(of: "highball", with: "highball glass")
    let iceName = RecipeDetailText.ice(ice).lowercased()
    let toppers = ingredients.filter { $0.amount == .approximate(.topUp) }.map(\.name)
    var steps: [String]
    switch technique {
    case .shake:
      steps = ["Shake all the ingredients with ice."]
      steps.append(
        ice == .none
          ? "Strain into a chilled \(glassName)." : "Strain into a \(glassName) over \(iceName).")
    case .stir:
      steps = ["Stir all the ingredients with ice until well chilled."]
      steps.append(
        ice == .none
          ? "Strain into a chilled \(glassName)." : "Strain into a \(glassName) over \(iceName).")
    case .build:
      steps = ["Fill a \(glassName) with \(ice == .none ? "ice" : iceName)."]
      steps.append(
        toppers.isEmpty ? "Add the ingredients and stir gently." : "Add the ingredients.")
    case .muddle:
      let first = ingredients.first.map { $0.name.lowercased() } ?? "fruit"
      steps = [
        "Muddle the \(first) in a \(glassName).",
        "Add the remaining ingredients and \(ice == .none ? "ice" : iceName), and stir.",
      ]
    case .blend:
      steps = ["Blend all the ingredients with crushed ice.", "Pour into a \(glassName)."]
    case .swizzle:
      steps = [
        "Add the ingredients to a \(glassName) filled with crushed ice.",
        "Swizzle until the glass frosts.",
      ]
    }
    if !toppers.isEmpty {
      steps.append("Top with \(Self.list(toppers.map { $0.lowercased() })).")
    }
    if !garnishes.isEmpty {
      steps.append("Garnish with \(Self.list(garnishes.map { $0.name.lowercased() })).")
    }
    return steps
  }

  private static func list(_ items: [String]) -> String {
    switch items.count {
    case 0: ""
    case 1: items[0]
    default: items.dropLast().joined(separator: ", ") + " and " + items.last!
    }
  }

  // MARK: Leftovers

  /// Chunks of `source` the sketch didn't use: most of their words appear nowhere in it.
  private func uncovered(_ source: String, by sketch: RecipeSketch) -> [String] {
    var used = Set<String>()
    for text in [sketch.name ?? ""] + sketch.ingredients.flatMap({ [$0.text, $0.nameHint ?? ""] })
      + sketch.garnishes + sketch.steps + sketch.notes
    {
      used.formUnion(IngredientMatcher.words(text))
    }
    var keywords = Set<String>()
    for entry in KeywordReader.techniqueWords { keywords.formUnion(entry.words) }
    for entry in KeywordReader.glassWords {
      for phrase in entry.words {
        keywords.formUnion(phrase.split(separator: " ").map(String.init))
      }
    }
    keywords.formUnion(["ice", "up", "crushed", "cubes", "cube", "served", "over", "neat", "glass"])
    keywords.formUnion([
      "glace", "glacons", "glacon", "pilee", "verre", "servir", "servi", "sur", "sans", "melange",
    ])
    var leftovers: [String] = []
    for line in source.components(separatedBy: .newlines) {
      for chunk in RecipeSketch.chunks(line, matcher: matcher) {
        let words = IngredientMatcher.words(chunk).filter {
          $0.count >= 3 && !Self.stopwords.contains($0)
        }
        guard !words.isEmpty else { continue }
        let covered = words.filter { used.contains($0) || keywords.contains($0) }.count
        if covered * 2 < words.count { leftovers.append(chunk) }
      }
    }
    return leftovers
  }

  private static let stopwords: Set<String> = [
    "the", "and", "with", "into", "for", "then", "that", "this", "your", "you", "some", "about",
    "until", "from", "over", "les", "des", "dans", "avec", "puis", "pour", "une", "sur", "bien",
    "jusqu", "que", "qui", "votre",
  ]

  // MARK: Text

  /// Folded and with whitespace and punctuation squashed, for "does the text say this" checks.
  static func squash(_ text: String) -> String {
    IngredientMatcher.words(text).joined(separator: " ")
  }

  private static func sameWords(_ a: String, _ b: String) -> Bool {
    let aw = Set(IngredientMatcher.words(a))
    let bw = Set(IngredientMatcher.words(b))
    return aw.isSuperset(of: bw) || bw.isSuperset(of: aw)
  }

  static func capitalized(_ text: String) -> String {
    guard let first = text.first else { return text }
    return String(first).uppercased() + text.dropFirst()
  }

  /// "piña colada" → "Piña Colada"; small words stay lowercase, capitals already there stay.
  static func titleCased(_ text: String) -> String {
    let small: Set<String> = ["a", "an", "and", "of", "the", "de", "la", "le", "in", "on", "with"]
    return text.split(separator: " ").enumerated().map { index, word in
      index > 0 && small.contains(String(word)) ? String(word) : capitalized(String(word))
    }.joined(separator: " ")
  }
}
