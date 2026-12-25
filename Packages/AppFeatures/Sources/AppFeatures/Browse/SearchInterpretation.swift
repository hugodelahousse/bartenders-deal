import Foundation
import RecipeKit

/// A sentence search turned into filters by the language model ("something bitter and stirred
/// with gin" → Gin · Bitter · Stirred). Every value is from RecipeKit's vocabularies; free-text
/// ingredients are kept only if some recipe in the library uses them.
///
/// Matching: within a field values are OR-ed (Gin or Rum), across fields AND-ed, like the facet
/// chips. Ingredients are AND-ed (each must be in the recipe); avoided flavors and ingredients
/// exclude a recipe. Results that hit more of the wanted flavors and ingredients come first.
struct SearchInterpretation: Hashable, Sendable {
  var spirits: Set<BaseSpirit> = []
  var categories: Set<IBACategory> = []
  var flavors: Set<FlavorProfile> = []
  var avoidedFlavors: Set<FlavorProfile> = []
  var strengths: Set<Strength> = []
  var techniques: Set<Technique> = []
  var glasses: Set<Glass> = []
  /// Folded ingredient terms ("lime", "campari") matched as substrings of ingredient names.
  var ingredients: [String] = []
  var avoidedIngredients: [String] = []

  var isEmpty: Bool { chips.isEmpty }

  /// What the user sees, in a fixed order, each removable.
  var chips: [Chip] {
    BaseSpirit.allCases.filter(spirits.contains).map(Chip.spirit)
      + ingredients.map(Chip.ingredient)
      + FlavorProfile.allCases.filter(flavors.contains).map(Chip.flavor)
      + Technique.allCases.filter(techniques.contains).map(Chip.technique)
      + Strength.allCases.filter(strengths.contains).map(Chip.strength)
      + Glass.allCases.filter(glasses.contains).map(Chip.glass)
      + IBACategory.allCases.filter(categories.contains).map(Chip.category)
      + FlavorProfile.allCases.filter(avoidedFlavors.contains).map(Chip.avoidedFlavor)
      + avoidedIngredients.map(Chip.avoidedIngredient)
  }

  enum Chip: Hashable, Sendable {
    case spirit(BaseSpirit)
    case category(IBACategory)
    case flavor(FlavorProfile)
    case avoidedFlavor(FlavorProfile)
    case strength(Strength)
    case technique(Technique)
    case glass(Glass)
    case ingredient(String)
    case avoidedIngredient(String)

    var title: String {
      switch self {
      case .spirit(let v): RecipeFormatting.name(v)
      case .category(let v): v.displayName
      case .flavor(let v): RecipeFormatting.name(v)
      case .avoidedFlavor(let v):
        String(
          localized: "Not \(RecipeFormatting.name(v).lowercased())",
          comment: "Search filter chip: a flavor the drink must not have, e.g. Not sweet")
      case .strength(let v): BrowseFilterValue.title(v)
      case .technique(let v): RecipeFormatting.participle(v)
      case .glass(let v): RecipeFormatting.name(v)
      case .ingredient(let v): v.prefix(1).uppercased() + v.dropFirst()
      case .avoidedIngredient(let v):
        String(
          localized: "No \(v)",
          comment: "Search filter chip: an ingredient the drink must not have, e.g. No egg")
      }
    }
  }

  mutating func remove(_ chip: Chip) {
    switch chip {
    case .spirit(let v): spirits.remove(v)
    case .category(let v): categories.remove(v)
    case .flavor(let v): flavors.remove(v)
    case .avoidedFlavor(let v): avoidedFlavors.remove(v)
    case .strength(let v): strengths.remove(v)
    case .technique(let v): techniques.remove(v)
    case .glass(let v): glasses.remove(v)
    case .ingredient(let v): ingredients.removeAll { $0 == v }
    case .avoidedIngredient(let v): avoidedIngredients.removeAll { $0 == v }
    }
  }

  func matches(_ item: BrowseItem) -> Bool {
    let recipe = item.recipe
    let tags = recipe.tags
    return (spirits.isEmpty || !spirits.isDisjoint(with: tags.baseSpirits))
      && (categories.isEmpty || recipe.ibaCategory.map(categories.contains) == true)
      && (flavors.isEmpty || !flavors.isDisjoint(with: tags.flavors))
      && avoidedFlavors.isDisjoint(with: tags.flavors)
      && (strengths.isEmpty || strengths.contains(tags.strength))
      && (techniques.isEmpty || techniques.contains(recipe.technique))
      && (glasses.isEmpty || glasses.contains(recipe.glass))
      && ingredients.allSatisfy(item.hasIngredient)
      && !avoidedIngredients.contains(where: item.hasIngredient)
  }

  /// How well a matching item fits: wanted flavors it has. Used to order results.
  func score(_ item: BrowseItem) -> Int {
    flavors.intersection(item.recipe.tags.flavors).count
  }

  /// How much of what the text names outright an item has: spirits and ingredients, then the
  /// method. What it rules out counts against it. Orders taste results, which aren't filtered.
  func mentionScore(_ item: BrowseItem) -> Int {
    // "Coffee" is a flavor in the filters; named here, it's what's in the drink.
    let wanted = ingredients + flavors.map(\.rawValue)
    var score = 3 * wanted.count(where: item.hasIngredient)
    if !spirits.isDisjoint(with: item.recipe.tags.baseSpirits) { score += 3 }
    if techniques.contains(item.recipe.technique) { score += 2 }
    let avoided = avoidedIngredients + avoidedFlavors.map(\.rawValue)
    if avoided.contains(where: item.hasIngredient) { score -= 100 }
    return score
  }
}

// MARK: - Building from model output

extension SearchInterpretation {
  /// Builds an interpretation from raw strings (the language model's output), keeping only values
  /// in RecipeKit's vocabularies and ingredients that some recipe in `vocabulary` uses.
  init(
    spirits: [String] = [], categories: [String] = [], flavors: [String] = [],
    avoidedFlavors: [String] = [], strengths: [String] = [], techniques: [String] = [],
    glasses: [String] = [], ingredients: [String] = [], avoidedIngredients: [String] = [],
    vocabulary: IngredientVocabulary
  ) {
    self.categories = Set(categories.compactMap(IBACategory.init(rawValue:)))
    for value in spirits + flavors + strengths + techniques + glasses + ingredients {
      add(value, negated: false, vocabulary: vocabulary)
    }
    for value in avoidedFlavors + avoidedIngredients {
      add(value, negated: true, vocabulary: vocabulary)
    }
    tidy()
  }

  /// Files a value under whichever vocabulary it belongs to, whatever the model called it
  /// ("sparkling" is a flavor even if the model said technique). Unknown values are dropped.
  mutating func add(_ raw: String, negated: Bool, vocabulary: IngredientVocabulary) {
    let key = Self.normalize(raw)
    if let spirit = BaseSpirit(rawValue: key) {
      if negated {
        avoidedIngredients += vocabulary.validate([raw])
      } else {
        spirits.insert(spirit)
      }
    } else if let flavor = FlavorProfile(rawValue: key) {
      if negated { avoidedFlavors.insert(flavor) } else { flavors.insert(flavor) }
    } else if let strength = Strength(rawValue: key) {
      if !negated {
        strengths.insert(strength)
      } else if strength == .strong {
        strengths.formUnion([.light, .medium])
      }
    } else if let technique = Technique(rawValue: key) {
      if !negated { techniques.insert(technique) }
    } else if let glass = Glass(rawValue: key) {
      if !negated { glasses.insert(glass) }
    } else {
      let terms = vocabulary.validate([raw])
      if negated { avoidedIngredients += terms } else { ingredients += terms }
    }
  }

  /// Removes duplicates and contradictions.
  mutating func tidy() {
    avoidedFlavors.subtract(flavors)
    // An ingredient that restates a chosen spirit or flavor ("rum" with spirit Rum, "coffee" with
    // flavor Coffee) would be a duplicate chip and a narrower filter; drop it.
    let restated = Set(spirits.map { BrowseItem.fold($0.rawValue) })
      .union(flavors.map { BrowseItem.fold($0.rawValue) })
    ingredients = ingredients.uniqued().filter { !restated.contains($0) }
    avoidedIngredients = avoidedIngredients.uniqued().filter { !ingredients.contains($0) }
  }

  /// Raw values are camelCase; the model and people write "spirit forward", "stirred", "bourbon".
  static func normalize(_ value: String) -> String {
    // Split camelCase humps first: the model often echoes raw values ("spiritForward").
    let spaced = value.reduce(into: "") { result, character in
      if character.isUppercase { result.append(" ") }
      result.append(character)
    }
    var words = BrowseItem.fold(spaced).lowercased().split { !$0.isLetter }.map(String.init)
    if words.count > 1, words.last == "glass" { words.removeLast() }
    let camel = words.enumerated().map { $0 == 0 ? $1 : $1.capitalized }.joined()
    return synonyms[camel] ?? camel
  }

  static let synonyms = [
    "shaken": "shake", "stirred": "stir", "built": "build", "blended": "blend",
    "frozen": "blend", "muddled": "muddle", "swizzled": "swizzle", "bourbon": "whiskey",
    "whisky": "whiskey", "rye": "whiskey", "cognac": "brandy", "rhum": "rhumAgricole",
    "citrusy": "citrus", "boozy": "strong", "fizzy": "sparkling", "bubbly": "sparkling",
    "bubbles": "sparkling", "prosecco": "wine", "champagne": "wine", "martini": "cocktail",
    "coupe": "cocktail",
    // French (#247), folded: what a French request says, or the model echoes from it
    "secoue": "shake", "frappe": "shake", "remue": "stir", "melange": "stir",
    "construit": "build", "mixe": "blend", "ecrase": "muddle", "amer": "bitter",
    "amere": "bitter", "acidule": "sour", "acidulee": "sour", "acide": "sour", "sucre": "sweet",
    "sucree": "sweet", "herbace": "herbal", "herbacee": "herbal", "fruite": "fruity",
    "fruitee": "fruity", "agrumes": "citrus", "exotique": "tropical", "cremeux": "creamy",
    "cremeuse": "creamy", "epice": "spicy", "epicee": "spicy", "fume": "smoky", "fumee": "smoky",
    "cafe": "coffee", "fleuri": "floral", "rafraichissant": "refreshing",
    "rafraichissante": "refreshing", "petillant": "sparkling", "petillante": "sparkling",
    "corse": "strong", "corsee": "strong", "fort": "strong", "forte": "strong", "leger": "light",
    "legere": "light", "eauDeVie": "brandy",
  ]
}

// MARK: - Lexical pass

extension SearchInterpretation {
  /// Spirits, techniques and ingredients the text names outright ("with rum and lime", "no egg").
  /// Complements the model, which sometimes stops after two criteria. A word is negated when "no",
  /// "not", "without"… comes before it in the same clause.
  mutating func addMentions(in text: String, vocabulary: IngredientVocabulary) {
    let folded = BrowseItem.fold(text).replacingOccurrences(of: "œ", with: "oe")
    let words = Self.frenchToEnglish(SentenceDetector.words(in: folded))
    let french = words.contains(where: Self.frenchCues.contains)
    var negated = false
    var index = 0
    while index < words.count {
      let word = words[index]
      let next = index + 1 < words.count ? words[index + 1] : ""
      if Self.negations.contains(word) {
        negated = true
      } else if Self.clauseBreaks.contains(word) {
        negated = false
      }
      // "sans alcool", "peu alcoolisé": the lightest drinks (the library has no alcohol-free
      // ones). "rhum" is rum in French, rhum agricole in English.
      if (word == "sans" || word == "peu") && next.hasPrefix("alcool") {
        strengths.insert(.light)
        negated = false
        index += 2
        continue
      }
      if word == "rhum" {
        if next == "agricole" {
          add("rhumAgricole", negated: negated, vocabulary: vocabulary)
          index += 2
        } else {
          add(french ? "rum" : "rhum", negated: negated, vocabulary: vocabulary)
          index += 1
        }
        continue
      }
      let key = Self.normalize(word)
      if BaseSpirit(rawValue: key) != nil || Self.mentionedTechniques.contains(word)
        || key == Strength.strong.rawValue
      {
        add(word, negated: negated, vocabulary: vocabulary)
      } else if index + 1 < words.count,
        let pair = vocabulary.knownPhrase(words[index] + " " + words[index + 1])
      {
        add(pair, negated: negated, vocabulary: vocabulary)
        index += 1
      } else if let single = vocabulary.knownPhrase(word) {
        add(single, negated: negated, vocabulary: vocabulary)
      }
      index += 1
    }
    tidy()
  }

  static let negations: Set<String> = [
    "no", "not", "without", "isn't", "isnt", "except", "hold", "skip", "nothing", "never",
    "sans", "pas", "ni", "jamais", "sauf",
  ]
  static let clauseBreaks: Set<String> = [
    "and", "with", "but", "that", "or", "plus", "et", "avec", "mais", "ou", "qui",
  ]
  static let mentionedTechniques: Set<String> = [
    "shaken", "stirred", "blended", "frozen", "muddled", "swizzled", "secoue", "frappe", "remue",
    "mixe",
  ]

  /// Words that say a request is in French.
  static let frenchCues: Set<String> = [
    "au", "aux", "avec", "sans", "et", "un", "une", "du", "de", "des", "le", "la", "les", "plus",
    "moins", "comme", "mais", "quelque", "chose", "pas", "trop", "je", "veux", "boisson",
  ]

  /// French ingredient names (#247) as the English words the library's ingredients use: "citron
  /// vert" → "lime", "blanc d'oeuf" → "egg white". Other words are kept.
  static func frenchToEnglish(_ words: [String]) -> [String] {
    var out: [String] = []
    var index = 0
    while index < words.count {
      if index + 2 < words.count,
        let english = frenchNames[words[index..<(index + 3)].joined(separator: " ")]
      {
        out += english.split(separator: " ").map(String.init)
        index += 3
      } else if index + 1 < words.count,
        let english = frenchNames[words[index] + " " + words[index + 1]]
      {
        out += english.split(separator: " ").map(String.init)
        index += 2
      } else {
        out.append(frenchNames[words[index]] ?? words[index])
        index += 1
      }
    }
    return out
  }

  /// Folded; "sucre" (sugar) is left out: folded, it's also "sucré" (sweet).
  private static let frenchNames: [String: String] = [
    "citron vert": "lime", "citrons verts": "lime", "citron": "lemon", "jus de citron": "lemon",
    "menthe": "mint", "basilic": "basil", "concombre": "cucumber", "gingembre": "ginger",
    "pamplemousse": "grapefruit", "ananas": "pineapple", "framboise": "raspberries",
    "framboises": "raspberries", "fraise": "strawberry", "fraises": "strawberry",
    "cerise": "cherry",
    "cerises": "cherry", "pomme": "apple", "peche": "peach", "miel": "honey", "oeuf": "egg",
    "blanc d oeuf": "egg white", "blanc d'oeuf": "egg white", "creme": "cream", "lait": "milk",
    "cafe": "coffee", "expresso": "espresso", "noix de coco": "coconut", "coco": "coconut",
    "eau gazeuse": "soda", "tonic": "tonic", "vermouth rouge": "sweet vermouth",
    "vermouth sec": "dry vermouth", "vin blanc": "white wine", "vin rouge": "red wine",
    "triple sec": "triple sec", "sirop d'orgeat": "orgeat", "orgeat": "orgeat",
    "liqueur de cafe": "coffee liqueur", "cassis": "cassis", "sel": "salt", "olive": "olive",
    "olives": "olive",
  ]
}

extension Array where Element: Hashable {
  fileprivate func uniqued() -> [Element] {
    var seen = Set<Element>()
    return filter { seen.insert($0).inserted }
  }
}

/// The ingredient names used in the library, folded, to validate free-text ingredient terms.
struct IngredientVocabulary: Sendable {
  private let names: [String]
  private let words: Set<String>

  init(recipes: [Recipe]) {
    names = Array(Set(recipes.flatMap { $0.ingredients.map { BrowseItem.fold($0.name) } }))
    words = Set(names.flatMap { $0.split(separator: " ").map(String.init) })
  }

  /// Folded, deduplicated terms that occur in some ingredient name ("Limes" → "lime"); unknown
  /// terms are dropped.
  func validate(_ terms: [String]) -> [String] {
    var result: [String] = []
    for raw in terms {
      let term = BrowseItem.fold(raw).trimmingCharacters(in: .whitespacesAndNewlines)
      guard !term.isEmpty else { continue }
      let candidates = term.hasSuffix("s") ? [term, String(term.dropLast())] : [term]
      if let known = candidates.first(where: contains), !result.contains(known) {
        result.append(known)
      }
    }
    return result
  }

  /// `phrase` (one or two folded words) if it names an ingredient by whole words and isn't a
  /// generic word like "fresh", "juice" or "sweet".
  func knownPhrase(_ phrase: String) -> String? {
    let parts = phrase.split(separator: " ").map(String.init)
    // "fresh lemon" is "lemon": a phrase can't start on a generic word.
    guard let first = parts.first, !Self.generic.contains(first),
      parts.allSatisfy(words.contains),
      names.contains(where: { " \($0) ".contains(" \(phrase) ") })
    else { return nil }
    return phrase
  }

  private func contains(_ term: String) -> Bool { names.contains { $0.contains(term) } }

  /// Words in ingredient names that don't name an ingredient on their own in a request.
  static let generic: Set<String> = [
    "fresh", "juice", "syrup", "simple", "white", "dry", "sweet", "red", "green", "sparkling",
    "water", "slice", "zest", "peel", "sprig", "leaves", "leaf", "wedge", "twist", "wheel",
    "cube", "cubes", "powder", "bitters", "liqueur", "light", "dark", "gold", "aged", "old",
    "london", "de", "of", "the", "and", "a", "cane", "superfine", "crushed", "ice", "top",
    "drops", "dash", "fruit", "cocktail", "drink", "spiced", "superior", "premium", "hot",
    "cold", "strong", "sour", "classic", "good", "cuban", "rich", "extra", "fine", "plain", "pure",
    "brewed", "made", "house", "homemade", "chilled", "large", "small", "whole", "ground",
  ]
}
