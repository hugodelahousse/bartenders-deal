/// Recipe steps written in French (#247), read by the English rules of `PreparationInstruction`:
/// each French word becomes the English word with the same role in a method ("Frapper" → shake,
/// "glace pilée" → crushed ice, "verre à mélange" → mixing glass). English words pass through.
///
/// Compiled for the website too (`Packages/PlateWasm`): plain dictionaries and loops only.
enum PreparationFrench {
  /// The words of a lowercased step, French ones replaced by their English counterparts and
  /// French articles dropped. A dropped word gives nothing; a phrase can give two words.
  static func englishWords(_ parts: [String]) -> [String] {
    // Elided articles and pronouns: "d'eau" → "eau", "n'ajoutez" → "ne ajoutez".
    var words: [String] = []
    for part in parts {
      var word = part
      var elided = false
      for prefix in ["jusqu'", "qu'", "d'", "l'", "n'", "s'", "j'", "c'"]
      where word.hasPrefix(prefix) && word.count > prefix.count {
        if prefix == "n'" { words.append("ne") }
        word = String(word.dropFirst(prefix.count))
        elided = true
        break
      }
      words.append(elided || hasAccent(word) ? fold(word) : word)
    }

    var out: [String] = []
    var i = 0
    while i < words.count {
      let word = words[i]
      let next = i + 1 < words.count ? words[i + 1] : ""
      let after = i + 2 < words.count ? words[i + 2] : ""
      // Phrases first.
      if let phrase = phrases[word + " " + next + " " + after] {
        out += phrase
        i += 3
        continue
      }
      if let phrase = phrases[word + " " + next] {
        out += phrase
        i += 2
        continue
      }
      // "ne secouez pas": one negation, scoped to the verb between.
      if word == "ne" {
        out.append("not")
        if after == "pas" || after == "jamais" || after == "plus" {
          if let verb = english(next, first: false) { out += verb } else { out.append(next) }
          i += 3
        } else {
          i += 1
        }
        continue
      }
      // A glacé cherry is a cherry, not ice.
      if word == "glace" && (next == "cherry" || next == "cherries") {
        out.append(word)
        i += 1
        continue
      }
      if word == "plus" {
        if next == "de" { out.append("more") }
        i += 1
        continue
      }
      if let mapped = english(word, first: out.isEmpty) {
        out += mapped
      } else {
        out.append(word)
      }
      i += 1
    }
    return out
  }

  /// The English for one folded French word, `[]` for an article, `nil` when it isn't French.
  private static func english(_ word: String, first: Bool) -> [String]? {
    // "Shaker avec de la glace", "Mixer au blender": the verb, at the start of a step. Elsewhere
    // "shaker" is the tin and "mixer" (in English) the soda.
    if first && (word == "shaker" || word == "shakez") { return ["shake"] }
    if first && word == "mixer" { return ["blend"] }
    if let mapped = words[word] { return mapped.isEmpty ? [] : [mapped] }
    return verbs[word].map { [$0] }
  }

  /// Several French words that mean one thing.
  static let phrases: [String: [String]] = [
    "verre a melange": ["mixing", "glass"], "verres a melange": ["mixing", "glass"],
    "cuillere de bar": ["barspoon"], "cuilleres de bar": ["barspoon"],
    "cuillere a melange": ["barspoon"], "eau gazeuse": ["soda"], "eau petillante": ["soda"],
    "a cote": ["alongside"], "un cote": ["one", "side"], "sur le cote": ["on", "side"],
    "un peu": ["little"], "jusqu a": ["until"], "faire flotter": ["float"],
    "dry shake": ["dry", "shake"], "reverse dry": ["reverse", "dry"],
  ]

  /// Nouns, adjectives and small words, folded, to the English word with their role. An empty
  /// string drops the word (articles, adverbs the English rules skip too).
  static let words: [String: String] = [
    // Articles, pronouns and adverbs
    "le": "", "la": "", "les": "", "un": "", "une": "", "des": "", "du": "", "de": "", "au": "",
    "aux": "", "a": "", "en": "", "votre": "", "vos": "", "son": "", "sa": "", "ses": "",
    "ce": "", "cette": "", "bien": "", "doucement": "", "delicatement": "", "legerement": "",
    "energiquement": "", "vigoureusement": "", "rapidement": "", "brievement": "",
    "lentement": "", "quelques": "", "y": "", "faire": "", "laisser": "",
    // Negation (scoped like the English)
    "pas": "not", "sans": "without", "jamais": "never", "eviter": "avoid", "evitez": "avoid",
    // Joining words the rules look at
    "et": "and", "puis": "then", "ensuite": "then", "apres": "then", "dans": "into",
    "sur": "over", "avec": "with", "depuis": "from", "par": "through", "retour": "back",
    "tout": "all", "tous": "all", "toute": "all", "toutes": "all", "reste": "rest",
    "restants": "remaining", "restant": "remaining", "restantes": "remaining",
    "encore": "more", "davantage": "more", "supplementaire": "extra", "autre": "another",
    "nouveau": "another", "nouvelle": "another", "moitie": "half", "demi": "half",
    "separement": "separately", "cote": "side", "fraiche": "fresh", "frais": "fresh",
    // Ice
    "glace": "ice", "glacons": "ice", "glacon": "ice", "concassee": "cracked",
    "concasse": "cracked", "pilee": "crushed", "pile": "crushed", "pilees": "crushed",
    "piles": "crushed", "ecrasee": "crushed", "ecrase": "crushed", "ecrasees": "crushed",
    "glacee": "chilled", "refroidi": "chilled", "refroidie": "chilled",
    // Vessels and tools
    "verre": "glass", "verres": "glass", "tasse": "cup", "timbale": "shaker", "timbales": "shaker",
    "chinois": "strain", "tamis": "strain", "passoire": "strain", "cuillere": "spoon",
    "cuilleres": "spoon", "paille": "straw", "pailles": "straw", "mixeur": "blend",
    "bord": "rim", "rebord": "rim", "contenu": "contents", "melange": "mixture",
    "boisson": "drink", "ingredients": "ingredients",
    "ingredient": "ingredients", "eau": "water", "chaude": "hot", "chaud": "hot",
    // Garnishes, coatings and foam
    "mousse": "foam", "sucre": "sugar", "sel": "salt", "menthe": "mint", "brin": "sprig",
    "brins": "sprig", "rondelle": "wheel", "rondelles": "wheel", "quartier": "wedge",
    "quartiers": "wedge", "zeste": "zest", "zestes": "zest", "ecorce": "peel", "tranche": "slice",
    "tranches": "slice", "cerise": "cherry", "cerises": "cherry", "grains": "beans",
    "fleur": "flower", "fleurs": "flower", "goutte": "drop", "gouttes": "drop", "trait": "dash",
    "traits": "dash", "decoration": "garnish", "garniture": "garnish", "peu": "little",
  ]

  /// Verbs, every form a recipe uses (infinitive, imperative, participle), folded.
  static let verbs: [String: String] = {
    var verbs: [String: String] = [:]
    let stems: [(String, String)] = [
      ("frapp", "shake"), ("secou", "shake"), ("agit", "shake"), ("shak", "shake"),
      ("remu", "stir"), ("melang", "stir"), ("tourn", "stir"),
      ("vers", "pour"), ("filtr", "strain"), ("tamis", "strain"),
      ("complet", "top"), ("allong", "top"), ("ajout", "add"), ("incorpor", "add"),
      ("pil", "muddle"), ("ecras", "muddle"), ("press", "squeeze"), ("exprim", "express"),
      ("decor", "garnish"), ("rinc", "rinse"), ("mix", "blend"),
      ("chauff", "heat"), ("rechauff", "warm"), ("prechauff", "warm"), ("vid", "empty"),
      ("jet", "discard"), ("egoutt", "drain"), ("retir", "remove"), ("depos", "place"),
      ("pos", "place"), ("plac", "place"), ("transvas", "transfer"), ("transfer", "transfer"),
      ("flott", "float"), ("napp", "float"), ("saupoudr", "sprinkle"), ("parsem", "sprinkle"),
      ("rap", "grate"), ("givr", "rim"), ("humect", "moisten"), ("tremp", "dip"),
      ("enrob", "coat"), ("frott", "rub"), ("mesur", "measure"), ("combin", "combine"),
    ]
    for (stem, english) in stems {
      for ending in ["er", "ez", "e", "es", "ee", "ees", "ant", "ons", "ent"] {
        verbs[stem + ending] = english
      }
    }
    // Participles that describe rather than act: "glace pilée" is crushed ice.
    for word in ["pile", "pilee", "piles", "pilees", "ecrase", "ecrasee", "ecrases", "ecrasees"] {
      verbs[word] = nil
    }
    verbs["jette"] = "discard"
    let irregular: [(String, String)] = [
      ("remplir", "fill"), ("remplissez", "fill"), ("rempli", "fill"), ("remplie", "fill"),
      ("servir", "serve"), ("servez", "serve"), ("servi", "serve"), ("servie", "serve"),
      ("garnir", "garnish"), ("garnissez", "garnish"), ("garni", "garnish"),
      ("garnie", "garnish"), ("construire", "build"), ("construisez", "build"),
      ("construit", "build"), ("construite", "build"), ("refroidir", "chill"),
      ("refroidissez", "chill"), ("rafraichir", "chill"), ("rafraichissez", "chill"),
      ("mixez", "blend"), ("mixe", "blend"), ("mixee", "blend"), ("blender", "blend"),
    ]
    for (word, english) in irregular { verbs[word] = english }
    // English words the endings make: "shaker" is the tin and "mixer" the soda, unless one starts
    // the step (`english(_:first:)`).
    for word in ["shaker", "mixer", "mixes", "shakes"] { verbs[word] = nil }
    return verbs
  }()

  private static func hasAccent(_ word: String) -> Bool {
    word.unicodeScalars.contains { $0.value > 127 }
  }

  /// Accents and ligatures dropped: "pilée" → "pilee", "œuf" → "oeuf".
  static func fold(_ word: String) -> String {
    var out = ""
    for character in word {
      switch character {
      case "à", "â", "ä": out.append("a")
      case "é", "è", "ê", "ë": out.append("e")
      case "î", "ï": out.append("i")
      case "ô", "ö": out.append("o")
      case "ù", "û", "ü": out.append("u")
      case "ç": out.append("c")
      case "œ": out += "oe"
      case "æ": out += "ae"
      default: out.append(character)
      }
    }
    return out
  }
}
