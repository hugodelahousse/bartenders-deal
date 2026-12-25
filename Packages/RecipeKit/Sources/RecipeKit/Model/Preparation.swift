import Foundation

/// An interpretation of the author's words, computed on demand. Nothing is written
/// back into the recipe. The timer, demonstration and finished glass share it.
public struct PreparationInstruction: Sendable {
  public let hint: PreparationHint?
  private func has(_ action: PreparationCue) -> Bool { hint?.actions.contains(action) == true }

  private let tokens: [String]
  private let words: Set<String>

  // Only fold words with the same role in a method. In particular "shaker" is
  // a vessel, "shaking" an action, and "crushed" describes the ice.
  private static let forms = [
    "shaking": "shake", "shaken": "shake", "shakes": "shake",
    "stirring": "stir", "stirred": "stir", "stirs": "stir", "swizzling": "swizzle",
    "muddling": "muddle", "muddled": "muddle", "pressing": "press", "bruising": "bruise",
    "blending": "blend", "pulsing": "pulse", "whizz": "whiz",
    "straining": "strain", "strained": "strain", "doublestrain": "strain", "finestrain": "strain",
    "sieve": "strain",
    "pouring": "pour", "poured": "pour", "transferring": "transfer",
    "adding": "add", "filling": "fill", "topping": "top", "rimming": "rim",
    "garnishing": "garnish", "garnished": "garnish", "decorating": "decorate",
    "drops": "drop", "dots": "dot", "dashes": "dash", "straws": "straw",
    "cubes": "cube", "pebbles": "pebble", "nugget": "pebble", "nuggets": "pebble",
    "froth": "foam", "crema": "foam", "foamy": "foam", "frothy": "foam",
    "lip": "rim", "edge": "rim", "tin": "shaker", "tins": "shaker",
    "prewarm": "warm", "preheat": "warm", "heating": "heat", "warming": "warm",
  ]

  public init(_ instruction: String, hint: PreparationHint? = nil) {
    self.hint = hint
    let raw = instruction.lowercased().replacingOccurrences(of: "’", with: "'")
    var tokens: [String] = []
    var skip = false
    let parts = raw.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "'" })
    // French steps (#247) become the English words with the same roles.
    for part in PreparationFrench.englishWords(parts.map { String($0) }) {
      let word = Self.forms[part] ?? part
      // Scope a negative to its target. "Don't shake, stir instead" and
      // "shake without ice" must retain the affirmative action.
      switch word {
      case "not", "don't", "never", "without", "avoid", "no", "skip", "omit":
        skip = true
      case "a", "an", "the", "any", "your", "it", "some", "of", "gently", "vigorously",
        "hard", "lightly", "briefly", "slowly", "really", "ever", "just":
        continue
      case _ where skip && ["crushed", "pebble", "fresh", "extra", "more", "bar"].contains(word):
        continue
      default:
        if !skip { tokens.append(word) }
        skip = false
      }
    }
    self.tokens = tokens
    words = Set(tokens)
  }

  private func any(_ choices: String...) -> Bool { choices.contains(where: words.contains) }
  private func pair(_ a: String, _ b: String) -> Bool {
    guard words.contains(a), words.contains(b) else { return false }
    return zip(tokens, tokens.dropFirst()).contains { $0 == a && $1 == b }
  }

  public var shake: Bool { has(.shake) || words.contains("shake") }
  public var stir: Bool {
    !shake
      && (has(.stir) || any("stir", "swizzle")
        || (any("lift", "mix", "spin") && any("spoon", "barspoon")))
  }
  public var muddle: Bool {
    has(.muddle) || any("muddle", "bruise", "mash", "press")
      || (words.contains("crush") && (!ice || mint))
  }
  public var mint: Bool { words.contains("mint") }
  public var blend: Bool { has(.blend) || any("blend", "pulse", "whiz", "blitz", "aerate") }
  public var warm: Bool {
    has(.warm) || any("warm", "heat") && any("glass", "mug", "cup", "goblet", "water", "shaker")
  }
  public var warmRinse: Bool {
    warm && any("water", "discard", "empty", "drain", "dump", "out")
  }
  public var empty: Bool {
    guard !warm, !transferToTin, !words.contains("strain") else { return false }
    return has(.empty) || tokens.first == "empty"
      || (any("discard", "remove", "empty", "drain", "toss") && any("ice", "water", "excess"))
      || (any("dump", "tip") && any("out", "spent", "old", "discard"))
      || (pair("pour", "out") && any("ice", "water"))
  }
  public var rim: Bool {
    guard !stir, !any("garnish", "perch", "clip", "hang") else { return false }
    if has(.saltRim) || has(.sugarRim) || has(.halfRim) { return true }
    let coating = any("salt", "sugar", "tajin", "salted", "sugared")
    if words.contains("rim") {
      return coating || any("wet", "moisten", "rub", "dip", "coat") || tokens.first == "rim"
    }
    return coating
      && (any("dip", "coat")
        || (["salt", "sugar"].contains(tokens.first ?? "")
          && any("glass", "highball", "coupe")))
  }
  public var halfRim: Bool {
    rim && (has(.halfRim) || words.contains("half") || pair("one", "side"))
  }
  public var sugarRim: Bool { rim && (has(.sugarRim) || any("sugar", "sugared")) }
  public var foam: Bool { has(.foamDots) || has(.spoonFoam) || any("foam", "head") }
  public var dotBitters: Bool {
    has(.foamDots)
      || any("bitters", "angostura", "amargo") && !shake && !stir && !shaker
        && (any("dot", "drop", "pipette", "drip", "speckle", "dab", "dotted")
          || (foam && any("on", "over", "onto", "across")))
  }
  public var spoonFoam: Bool {
    has(.spoonFoam)
      || foam && !dotBitters && !shake
        && any("spoon", "dollop", "float", "spread", "cap", "crown", "layer")
  }
  public var garnish: Bool {
    guard !rim && !spoonFoam && !dotBitters && !muddle else { return false }
    return has(.garnish)
      || any("garnish", "decorate", "adorn", "tuck", "perch", "clip", "grate", "dust", "sprinkle")
      || (any(
        "finish", "top", "add", "place", "express", "twist", "slap", "float", "nestle", "slide",
        "hang", "drop", "squeeze")
        && any(
          "sprig", "wheel", "twist", "peel", "wedge", "slice", "zest", "shell", "cherry", "olives",
          "olive", "beans", "flower"))
  }
  public var straws: Bool { has(.straw) || words.contains("straw") }
  public var onSide: Bool {
    has(.sidePour) || any("alongside", "separately", "chaser", "sidecar") || pair("on", "side")
      || pair("separate", "shot") || pair("separate", "glass")
  }
  public var shaker: Bool {
    has(.loadShaker) || has(.transferToShaker) || (!has(.serve) && words.contains("shaker"))
  }
  public var fromShaker: Bool { pair("from", "shaker") || pair("out", "shaker") }
  public var mixingGlass: Bool {
    has(.mixingGlass) || pair("mixing", "glass") || pair("mixing", "beaker")
      || pair("mixing", "jug")
  }
  public var transferToTin: Bool {
    if has(.transferToShaker) { return true }
    guard let tin = tokens.lastIndex(of: "shaker"),
      any("strain", "return", "transfer", "pour", "filter", "decant")
    else { return false }
    let direction = tokens[..<tin].last { ["to", "into", "from", "in", "back"].contains($0) }
    guard direction != nil && direction != "from" else { return false }
    return any(
      "strain", "return", "transfer", "filter", "decant", "back", "mixture", "contents", "drink")
  }
  public var serve: Bool {
    guard !transferToTin && !rim && !empty && (!mixingGlass || pair("from", "mixing")) else {
      return false
    }
    return has(.serve) || any("strain", "filter", "decant", "unstrained") || pair("serve", "in")
      || pair("serve", "over")
      || (any("pour", "transfer", "tip", "dump")
        && (pair("pour", "into") || any("mixture", "contents", "drink", "all")
          || pair("over", "ice") || pair("transfer", "to") || pair("transfer", "into")
          || fromShaker))
  }
  public var ice: Bool {
    has(.addIce) || has(.topUpIce) || (words.contains("ice") && !pair("ice", "cream"))
      || any("pebble", "iced")
      || (words.contains("cube") && !pair("sugar", "cube"))
  }
  public var pebble: Bool { words.contains("pebble") }
  public var crushed: Bool { any("crushed", "cracked", "shaved") }
  public var topUp: Bool {
    has(.topUpIce)
      || (ice || pair("another", "scoop")) && !empty && !shake && !shaker && !serve && !blend
        && (any(
          "more", "extra", "another", "additional", "refill", "heap", "mound", "crown", "replenish")
          || pair("top", "up") || pair("top", "off"))
  }
  public var iceAfterPour: Bool {
    guard let first = tokens.firstIndex(of: "ice") else { return false }
    return tokens[..<first].contains("then") || pair("and", "fill") && !shaker
  }
  public var collective: Bool {
    words.contains("everything") || pair("remaining", "ingredients") || pair("rest", "ingredients")
      || pair("add", "rest")
      || (words.contains("all")
        && any("ingredients", "liquids", "components", "except", "but", "together"))
  }
  public var splash: Bool { any("splash", "dash", "little") }
}

/// Resolve instructions that depend on what happened earlier, e.g. "another
/// scoop" needs an initial bed of ice, and dots need a head of foam.
public struct PreparationMethod: Sendable {
  public let steps: [PreparationInstruction]
  public let foamBitters: Int?
  public let iceTopUp: Int?
  public let serving: Int?

  public init(_ recipe: Recipe, hints: [Int: PreparationHint] = [:]) {
    let steps = recipe.plainTextSteps.enumerated().map {
      PreparationInstruction($0.element, hint: hints[$0.offset])
    }
    self.steps = steps
    // "Pour the gin into a tin" measures an ingredient. A later "pour
    // into a coupe" moves a drink that has already been mixed.
    serving = steps.indices.first { i in
      steps[i].serve && !steps[i].transferToTin && (!steps[i].shaker || steps[i].fromShaker)
    }
    let foaming = recipe.ingredients.contains {
      let name = $0.name.lowercased()
      return name.contains("egg white") || name.contains("aquafaba") || name.contains("foam")
    }
    foamBitters = steps.indices.first { i in
      steps[i].dotBitters
        && (steps[i].foam || steps[..<i].contains(where: { $0.spoonFoam })
          || (foaming && steps[..<i].contains(where: { $0.serve })))
    }
    if recipe.ice == .pebble || recipe.ice == .crushed {
      iceTopUp = steps.indices.first { i in
        steps[i].topUp && (steps[..<i].contains { $0.ice || $0.serve })
      }
    } else {
      iceTopUp = nil
    }
  }
}
