import Foundation
import RecipeKit

/// One serving, inferred from ingredient roles. No model download, lookup by drink
/// name or network request. All estimates stay in a draft until explicitly saved.
enum MenuRecipe {
  private enum Role {
    case spirit, modifier, sweet, sour, juice, herb, seasoning, egg, creamy, sparkling, other
  }

  private struct Part {
    var name: String
    var role: Role
    var amount: Amount?

    init(_ name: String, _ role: Role, _ amount: Amount? = nil) {
      self.name = name
      self.role = role
      self.amount = amount
    }
  }

  static func isDrinkIngredient(_ text: String) -> Bool {
    switch part(text).role {
    case .spirit, .modifier, .sparkling: true
    default:
      !Set(IngredientMatcher.words(text)).isDisjoint(with: [
        "juice", "syrup", "tea", "liqueur", "espresso",
      ])
    }
  }

  private static func part(_ text: String) -> Part {
    let text = english(text) ?? text
    guard text.contains(where: \.isNumber) else { return classify(text) }
    let line = LineAmount(text)
    if case .measured(let value, let high, let unit) = line.amount, !line.name.isEmpty {
      var item = classify(line.name)
      item.amount = .measured(Measure(value, upTo: high, unit))
      return item
    }
    return classify(text)
  }

  /// A French menu's flavor in the English the rest reads (#247): "citron vert" → "lime",
  /// "sirop de gingembre" → "ginger syrup", "rhum ambré" → "dark rum". `nil` when it isn't French.
  static func english(_ text: String) -> String? {
    let key = IngredientMatcher.words(text).joined(separator: " ")
    if let word = frenchWords[key] { return word }
    let shapes: [(String, String)] = [
      ("sirop de ", " syrup"), ("sirop d ", " syrup"), ("jus de ", " juice"), ("jus d ", " juice"),
      ("liqueur de ", " liqueur"), ("liqueur d ", " liqueur"), ("puree de ", " puree"),
      ("puree d ", " puree"), ("the ", " tea"), ("infusion de ", " tea"),
    ]
    for (prefix, suffix) in shapes where key.hasPrefix(prefix) {
      let rest = String(key.dropFirst(prefix.count))
      guard !rest.isEmpty else { continue }
      return (frenchWords[rest] ?? rest) + suffix
    }
    return nil
  }

  private static let frenchWords: [String: String] = [
    "citron vert": "lime", "citron": "lemon", "agrumes": "citrus", "menthe": "mint",
    "basilic": "basil", "coriandre": "cilantro", "concombre": "cucumber", "sel": "salt",
    "cannelle": "cinnamon", "muscade": "nutmeg", "noix de muscade": "nutmeg", "poivre": "pepper",
    "piment": "chipotle", "vanille": "vanilla", "sucre": "sugar", "eau gazeuse": "soda",
    "eau petillante": "soda", "cidre": "cider", "ananas": "pineapple", "pamplemousse": "grapefruit",
    "canneberge": "cranberry", "pomme": "apple", "mandarine": "mandarin", "carotte": "carrot",
    "coco": "coconut", "noix de coco": "coconut", "banane": "banana", "chocolat": "chocolate",
    "miel": "honey", "gingembre": "ginger", "rhubarbe": "rhubarb", "fruits rouges": "berry",
    "baies": "berry", "fraise": "strawberry", "framboise": "raspberry", "peche": "peach",
    "poire": "pear", "cassis": "blackcurrant", "sureau": "elderflower",
    "fleur de sureau":
      "elderflower", "blanc d oeuf": "egg white", "blanc oeuf": "egg white", "oeuf": "egg white",
    "rhum": "rum", "rhum blanc": "white rum", "rhum ambre": "dark rum", "rhum vieux": "aged rum",
    "vermouth rouge": "sweet vermouth", "vermouth sec": "dry vermouth",
    "vermouth blanc":
      "blanc vermouth", "vin blanc": "white wine", "vin rouge": "red wine", "cafe": "coffee",
    "expresso": "espresso", "the": "tea", "lait": "milk", "creme": "cream", "biere": "beer",
    "vin effervescent": "sparkling wine", "mousseux": "sparkling wine", "whisky": "whisky",
    "eau de vie": "brandy", "amer": "bitter", "bitter": "bitter", "creme de coco": "coconut",
    "lait de coco": "coconut milk", "cafe froid": "cold brew coffee",
  ]

  private static func classify(_ text: String) -> Part {
    switch text {
    case "eggwhite", "egg white", "egg-white", "aquafaba":
      return Part(text == "aquafaba" ? text : "pasteurized egg white", .egg, .ml(20))
    case "mint", "basil", "cilantro":
      return Part(text, .herb, .measured(Measure(6, .leaf)))
    case "cucumber": return Part(text, .herb, .measured(Measure(3, .slice)))
    case "salt", "cinnamon", "nutmeg", "pepper", "peppers":
      return Part(
        text == "peppers" ? "cracked pepper" : text, .seasoning, .measured(Measure(1, .pinch)))
    case "vanilla", "vanilla extract":
      return Part("vanilla extract", .seasoning, .measured(Measure(3, .drop)))
    case "sugar": return Part(text, .sweet, .measured(Measure(1, .teaspoon)))
    case "soda", "club soda": return Part("soda water", .sparkling)
    case "tonic": return Part("tonic water", .sparkling)
    case "cider": return Part("sparkling cider", .sparkling)
    case "lemon", "lime", "citrus", "lemon juice", "lime juice":
      return Part(text.contains("lime") ? "lime juice" : "lemon juice", .sour)
    case "pineapple", "mandarin", "carrot", "orange", "grapefruit", "cranberry", "apple":
      return Part(text + " juice", .juice)
    case "coconut": return Part("cream of coconut", .creamy)
    case "banana", "chocolate": return Part(text + " liqueur", .sweet)
    case "ancho": return Part("ancho chile liqueur", .sweet)
    case "honey", "ginger", "rhubarb", "berry", "chipotle", "agave", "simple":
      return Part(text + " syrup", .sweet)
    default: break
    }

    let words = Set(IngredientMatcher.words(text))
    func includes(_ terms: String...) -> Bool { !words.isDisjoint(with: terms) }
    if includes("bitters", "tincture") {
      return Part(text, .seasoning, .measured(Measure(2, .dash)))
    }
    if includes("soda", "tonic", "cider", "beer", "prosecco", "champagne", "sparkling") {
      return Part(text, .sparkling)
    }
    if includes(
      "shrub", "syrup", "cordial", "liqueur", "orgeat", "grenadine", "cointreau", "curacao", "sec")
    {
      return Part(text, .sweet)
    }
    if includes(
      "vermouth", "bitter", "aperol", "campari", "amaro", "sherry", "wine", "lillet", "fernet")
    {
      return Part(text, .modifier)
    }
    if includes(
      "gin", "rum", "rhum", "vodka", "bourbon", "rye", "mezcal", "tequila", "brandy",
      "whiskey", "whisky", "scotch", "cognac", "pisco", "cachaca", "calvados")
    {
      return Part(text, .spirit)
    }
    if includes("juice") && includes("lime", "lemon") { return Part(text, .sour) }
    if includes("milk", "cream") { return Part(text, .creamy) }
    if includes("coffee", "brew") {
      return Part(includes("brew") ? "cold brew coffee" : text, .juice)
    }
    if includes("juice", "tea", "espresso", "puree", "nectar") { return Part(text, .juice) }
    if text.contains("-") { return Part(text + " syrup", .sweet) }
    return Part(text, .other)
  }

  /// A pour in the user's unit, in measures a jigger has: ml to the half, ounces to the quarter,
  /// and 5 or 10 ml as teaspoons, as `RecipeQuantities` shows them. Spoons and counts stay.
  private static func pour(_ amount: Amount, in unit: VolumeUnit) -> Amount {
    guard case .measured(let measure) = amount, measure.unit == .ml || measure.unit == .oz,
      measure.unit != unit.measureUnit
    else { return amount }
    let spoons =
      unit == .oz && measure.upTo == nil && RecipeQuantities.useTeaspoons(measure.value)
    guard var poured = measure.converted(to: spoons ? .teaspoon : unit.measureUnit) else {
      return amount
    }
    let steps = unit == .ml ? 2.0 : 4.0
    func rounded(_ value: Double) -> Double { (value * steps).rounded() / steps }
    poured.value = rounded(poured.value)
    poured.upTo = poured.upTo.map(rounded).flatMap { $0 > poured.value ? $0 : nil }
    // Too little for a jigger's smallest mark: leave it as printed.
    return poured.value > 0 ? .measured(poured) : amount
  }

  static func recipe(for drink: MenuDrink, volumeUnit: VolumeUnit) -> ParsedRecipe {
    let agaveBase = drink.ingredients.contains { $0.contains("tequila") || $0.contains("mezcal") }
    var parts = drink.ingredients.map { part($0 == "citrus" && agaveBase ? "lime" : $0) }
    func count(_ role: Role) -> Int { parts.filter { $0.role == role }.count }
    let fizzy = count(.sparkling) > 0
    let egg = count(.egg) > 0
    let creamy = count(.creamy) > 0
    let sour = count(.sour) > 0
    let shrub = parts.contains { $0.name.contains("shrub") }
    let spirits = count(.spirit)
    let juices = count(.juice)
    let sweetJuice = parts.contains { $0.role == .juice && $0.name.contains("juice") }
    let stirred = !sour && !egg && !creamy && juices == 0 && count(.herb) == 0
    let milkPunch = creamy && !sour && juices == 0 && !egg && !fizzy && count(.herb) == 0
    if milkPunch, parts.contains(where: { $0.name == "cream of coconut" }) {
      parts.append(Part("coconut milk", .creamy, .ml(45)))
    }
    if sour && count(.sweet) == 0 && !creamy && count(.modifier) == 0 {
      parts.append(Part("simple syrup", .sweet))
    }
    let sweets = count(.sweet)
    let sours = count(.sour)
    let toppers = count(.sparkling)
    let modifiers = count(.modifier)
    let firstSpirit = parts.firstIndex { $0.role == .spirit }
    let ingredients = parts.enumerated().map { index, part -> ParsedIngredient in
      let ml: Double
      switch part.role {
      case .spirit:
        if spirits == 2 {
          ml = index == firstSpirit ? 30 : 15
        } else {
          ml = spirits > 2 ? 15 : (stirred && modifiers >= 2 ? 30 : 45)
        }
      case .modifier: ml = stirred ? (modifiers > 1 && spirits > 1 ? 22.5 : 30) : 15
      case .sour: ml = sours > 1 ? 10 : (shrub || juices > 1 ? 15 : 22.5)
      case .juice: ml = juices > 1 || part.name.contains("tea") ? 30 : 45
      case .sweet:
        if part.name.contains("shrub") {
          ml = 22.5
        } else if sweets > 1 {
          ml = 10
        } else {
          ml = sweetJuice || creamy || modifiers > 0 ? 15 : 20
        }
      case .creamy: ml = 22.5
      case .sparkling: ml = toppers > 1 ? 45 : 75
      default: ml = 15
      }
      return ParsedIngredient(
        name: RecipeAssembler.capitalized(part.name),
        amount: pour(part.amount ?? .ml(ml), in: volumeUnit))
    }

    let technique: Technique = milkPunch ? .blend : stirred ? (fizzy ? .build : .stir) : .shake
    let tropical = creamy && juices > 0
    let glass: Glass = fizzy ? .highball : egg ? .cocktail : tropical ? .hurricane : .rocks
    let ice: Ice = milkPunch || glass == .cocktail ? .none : tropical ? .crushed : .cubes
    let steps = method(parts, technique: technique, glass: glass, ice: ice)
    return ParsedRecipe(
      name: drink.name, ingredients: ingredients, steps: steps, technique: technique, glass: glass,
      ice: ice,
      uncertain: Set(ingredients.indices.map(ParsedRecipe.Field.ingredient))
        .union([.name, .steps, .technique, .glass, .ice]),
      sourceText: drink.source)
  }

  /// Each ingredient appears by name so StepTagger can attach its scalable quantity.
  private static func method(_ parts: [Part], technique: Technique, glass: Glass, ice: Ice)
    -> [String]
  {
    let herbs = parts.filter { $0.role == .herb }
    let mix = parts.filter { $0.role != .herb && $0.role != .sparkling }
    let top = parts.filter { $0.role == .sparkling }
    func list(_ group: [Part]) -> String {
      group.map(\.name).formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
    }
    var steps: [String] = []
    if !herbs.isEmpty { steps.append("Gently press the \(list(herbs)) in a shaker.") }
    switch technique {
    case .blend:
      steps.append("Blend the \(list(mix)) until smooth.")
      steps.append("Chill thoroughly, then pour into a cold rocks glass.")
    case .build:
      steps.append("Fill a highball with ice cubes.")
      if !mix.isEmpty { steps.append("Add the \(list(mix)).") }
    case .stir:
      steps.append("Add the \(list(mix)) to a mixing glass.")
      steps.append("Stir with ice for 25 seconds.")
      steps.append("Strain over a large cube in a rocks glass.")
    default:
      if !mix.isEmpty { steps.append("Add the \(list(mix)) to the shaker.") }
      if parts.contains(where: { $0.role == .egg }) {
        steps.append("Shake without ice for 15 seconds to build foam.")
      }
      steps.append("Add ice and shake hard for 12 seconds.")
      if ice == .none {
        steps.append("Fine-strain into a chilled coupe.")
      } else if ice == .crushed {
        steps.append("Strain into a hurricane glass filled with crushed ice.")
      } else {
        let vessel = glass == .highball ? "highball" : "rocks glass"
        steps.append("Fine-strain into a \(vessel) over fresh ice.")
      }
    }
    if !top.isEmpty { steps.append("Top with \(list(top)) and stir gently.") }
    return steps
  }
}

extension RecipeDraft {
  /// Volumes are in the unit the user pours in, like Describe It's.
  init(
    menuDrink: MenuDrink, id: RecipeID = UserRecipes.newID(), volumeUnit: VolumeUnit = .preferred
  ) {
    self.init(parsed: MenuRecipe.recipe(for: menuDrink, volumeUnit: volumeUnit), id: id)
    notice = String(
      localized:
        "Estimated from the menu. Check the ingredients, amounts and method before saving.")
  }
}
