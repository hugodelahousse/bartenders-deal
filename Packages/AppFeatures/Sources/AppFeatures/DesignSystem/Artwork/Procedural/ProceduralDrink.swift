import RecipeKit
import SwiftUI

// Procedural placeholder drinks (#31): a stopgap that draws every recipe from its data until
// richer art lands. Everything lives in this folder so it can be swapped out in one go.

extension PlaceholderArt {
  /// Placeholder art for a recipe: a procedural drawing of the drink in its glass, with its ice,
  /// color and garnish. This is what recipes without a painted illustration show.
  public init(recipe: Recipe) {
    self.init(seed: recipe.id)
    glass = Glass(recipe.glass)
    drink = ProceduralDrink(recipe: recipe)
  }
}

/// What to draw for a drink, derived from its recipe. A small value so art stays `Hashable`.
public struct ProceduralDrink: Hashable, Sendable {
  public enum IceKind: Hashable, Sendable { case none, bigCube, cubes, crushed, cracked }

  public enum Garnish: Hashable, Sendable {
    case wheel(RGBA), wedge(RGBA), twist(RGBA)
    case berries(RGBA)
    case cherry, olive, grapes, mint, coffeeBeans, nutmeg, pineapple, chili, celery, cucumber
    case passionFruit
  }

  public var glass: RecipeKit.Glass
  public var ice: IceKind
  /// Blended color of the drink; `alpha` is how dense (opaque) it looks.
  public var liquid: RGBA
  /// Foam or cream float on top.
  public var foam: RGBA?
  /// A layer floated on top (red wine on a New York Sour, Islay on a Penicillin).
  public var float: RGBA?
  /// A heavy syrup sunk to the bottom of a built drink (grenadine in a Tequila Sunrise).
  public var sink: RGBA?
  /// A V-shaped martini glass instead of a coupe, for the drinks served in one.
  public var vShaped: Bool
  public var sparkling: Bool
  /// Salt or sugar rim.
  public var rim: Bool
  public var garnishes: [Garnish]
  /// Stable per-recipe jitter (ice placement, bubbles).
  public var seed: UInt64

  public init(
    glass: RecipeKit.Glass, ice: IceKind = .none, liquid: RGBA, foam: RGBA? = nil,
    float: RGBA? = nil, sink: RGBA? = nil, vShaped: Bool = false, sparkling: Bool = false,
    rim: Bool = false, garnishes: [Garnish] = [], seed: UInt64 = 1
  ) {
    self.glass = glass
    self.ice = ice
    self.liquid = liquid
    self.foam = foam
    self.float = float
    self.sink = sink
    self.vShaped = vShaped
    self.sparkling = sparkling
    self.rim = rim
    self.garnishes = garnishes
    self.seed = seed
  }

  public init(recipe: Recipe) {
    let mix = recipe.mixIngredients
    let names = mix.map { $0.name.lowercased() }
    func has(_ words: String...) -> Bool {
      names.contains { n in words.contains { n.contains($0) } }
    }

    glass = recipe.glass
    seed = recipe.id.unicodeScalars.reduce(UInt64(5381)) { ($0 &* 33) &+ UInt64($1.value) }
    ice =
      switch recipe.ice {
      case .none: .none
      case .cubes:
        (recipe.glass == .rocks || recipe.glass == .doubleRocks) && recipe.technique == .stir
          ? .bigCube : .cubes
      case .crushed, .pebble: .crushed
      case .cracked: .cracked
      }
    let floated = mix.first { ($0.note ?? "").lowercased().contains("float") }
    let sunk =
      recipe.technique == .build
      ? mix.first { i in
        ["grenadine", "mûre"].contains { i.name.lowercased().contains($0) }
      }
      : nil
    float = floated.map { Self.color(of: $0.name) }
    sink = sunk.map { Self.color(of: $0.name) }
    let layered = [floated, sunk].compactMap { $0 }
    liquid = Self.blend(mix.filter { !layered.contains($0) })
    let name = recipe.name.lowercased()
    vShaped = ["martini", "vesper", "cosmopolitan", "gibson"].contains { name.contains($0) }
    sparkling = has(
      "champagne", "prosecco", "sparkling", "soda", "tonic", "ginger beer", "ginger ale", "cola",
      "lager")
    if has("egg white") {
      foam = RGBA(hex: 0xF4EEE2)
    } else if has("hot coffee") && has("cream") {
      foam = RGBA(hex: 0xF2E8D6)
    } else if has("espresso") && recipe.technique == .shake {
      foam = RGBA(hex: 0xC8A070)
    } else {
      foam = nil
    }
    let garnishNames = recipe.garnishes.map { $0.name.lowercased() }
    rim = garnishNames.contains { $0.contains("rim") }
    garnishes = Array(garnishNames.compactMap(Self.garnish).prefix(2))
  }

  // MARK: Color

  /// Ingredient → color and tint strength (0 = clear, 1 = fully colors the drink). First match
  /// wins, so specific names come before general ones.
  static let palette: [(words: [String], color: UInt32, strength: Double)] = [
    (["bitters"], 0x6A1A0A, 1),
    (["campari"], 0xC0141C, 1),
    (["aperol"], 0xF2581B, 0.9),
    (["sweet vermouth"], 0x7A2A10, 0.8),
    (["dry vermouth", "white wine", "lillet"], 0xE8DCA0, 0.2),
    (["blue cura"], 0x1E7FD8, 1),
    (["grand marnier"], 0xC87A20, 0.5),
    (["coffee liqueur", "espresso", "coffee", "cola"], 0x1E0E06, 1),
    (["coconut cream", "cream", "egg yolk"], 0xF2E8D6, 1),
    (["egg white"], 0xF4EEE2, 0.3),
    (["lime"], 0xD8E6A0, 0.35),
    (["lemon"], 0xF0E8A8, 0.35),
    (["orange juice"], 0xF5A030, 0.9),
    (["orange flower"], 0xF2EEE4, 0.05),
    (["pineapple"], 0xF2D060, 0.7),
    (["grapefruit"], 0xF4A898, 0.6),
    (["cranberry", "grenadine", "raspberry"], 0xC0142C, 1),
    (["tomato"], 0xB8281A, 1),
    (["passion fruit"], 0xF0B020, 0.8),
    (["peach"], 0xF4C8A0, 0.6),
    (["cassis", "mûre", "port", "red wine"], 0x5A0A22, 1),
    (["violette"], 0x8A70C0, 0.6),
    (["white crème", "white cr"], 0xF2EEE4, 0.05),
    (["cacao"], 0x4A220E, 0.9),
    (["menthe"], 0x20A040, 1),
    (["green chartreuse"], 0x8CB828, 0.8),
    (["yellow chartreuse", "galliano", "suze"], 0xE8D040, 0.6),
    (["cherry"], 0x8A1020, 0.8),
    (["maraschino", "triple sec", "cointreau", "curaçao", "falernum", "orgeat"], 0xF0E8D8, 0.15),
    (["cynar", "fernet", "averna"], 0x2A1A0A, 1),
    (["pimm"], 0x8A3A1A, 0.8),
    (["marmalade"], 0xE89030, 0.3),
    (["olive brine"], 0xD8D4B0, 0.3),
    (["lager"], 0xE8C860, 0.7),
    (["absinthe", "pernod"], 0xB8D080, 0.4),
    (["dark rum", "blackstrap", "gosling", "demerara rum", "molasses"], 0x5A2A0A, 0.9),
    (
      ["honey", "agave", "demerara", "amaretto", "frangelico", "bénédictine", "drambuie", "amaro"],
      0xC0701E, 0.45
    ),
    (["sherry"], 0xC08A3A, 0.6),
    (["champagne", "prosecco", "sparkling", "ginger"], 0xEEDC9A, 0.25),
    (
      [
        "whisk", "bourbon", "rye", "scotch", "islay", "cognac", "brandy", "calvados", "aged",
        "gold",
        "amber", "jamaican", "profundo", "smoky", "nonino",
      ], 0xB8641C, 0.7
    ),
    (["tabasco", "hot sauce", "worcestershire", "chili"], 0x8A1A0A, 1),
  ]

  static func color(of ingredient: String) -> RGBA {
    let name = ingredient.lowercased()
    return RGBA(hex: palette.first { $0.words.contains { name.contains($0) } }?.color ?? 0xF2EEE4)
  }

  /// Volume-weighted blend. Clear ingredients dilute the color and make the drink more see-through.
  static func blend(_ ingredients: [RecipeIngredient]) -> RGBA {
    var r = 0.0, g = 0.0, b = 0.0, weight = 0.0, volume = 0.0
    for ingredient in ingredients {
      let ml = millilitres(ingredient.amount)
      let name = ingredient.name.lowercased()
      let match = palette.first { $0.words.contains { name.contains($0) } }
      let color = RGBA(hex: match?.color ?? 0xF2EEE4)
      let strength = match?.strength ?? 0.05
      let w = ml * strength
      r += color.red * w
      g += color.green * w
      b += color.blue * w
      weight += w
      volume += ml
    }
    guard weight > 0, volume > 0 else { return RGBA(hex: 0xF2EEE4, alpha: 0.3) }
    let density = min(1, weight / volume)
    // A little more saturated than the plain blend, so the drink is the one rich color.
    let color = RGBA(red: r / weight, green: g / weight, blue: b / weight).saturated(1.3)
    return color.opacity(0.4 + 0.55 * density)
  }

  static func millilitres(_ amount: Amount?) -> Double {
    switch amount {
    case .measured(let m): m.millilitres ?? (m.unit == .dash || m.unit == .drop ? 1 : 10)
    case .approximate(.topUp, _): 90
    case .approximate(.splash, _): 10
    case .approximate: 2
    case nil: 5
    }
  }

  // MARK: Garnish

  static func garnish(_ name: String) -> Garnish? {
    if name.contains("rim") || name.contains("bitters") || name.contains("candied") { return nil }
    if name.contains("olive") { return .olive }
    if name.contains("cherr") { return .cherry }
    if name.contains("mint") { return .mint }
    if name.contains("coffee") { return .coffeeBeans }
    if name.contains("nutmeg") { return .nutmeg }
    if name.contains("pineapple") { return .pineapple }
    if name.contains("blackberr") || name.contains("blueberr") {
      return .berries(RGBA(hex: 0x2A0A22))
    }
    if name.contains("berr") { return .berries(RGBA(hex: 0xC01830)) }
    if name.contains("cucumber") { return .cucumber }
    if name.contains("grapes") { return .grapes }
    if name.contains("chili") { return .chili }
    if name.contains("celery") { return .celery }
    if name.contains("passion") { return .passionFruit }
    let color: RGBA =
      if name.hasPrefix("lime") {
        RGBA(hex: 0x7EA044)
      } else if name.hasPrefix("orange") {
        RGBA(hex: 0xD8822C)
      } else if name.hasPrefix("grapefruit") {
        RGBA(hex: 0xD07060)
      } else {
        RGBA(hex: 0xE2C450)
      }
    if name.contains("twist") || name.contains("peel") || name.contains("zest") {
      return .twist(color)
    }
    if name.contains("wedge") { return .wedge(color) }
    if name.contains("wheel") || name.contains("slice") || name.contains("citrus") {
      return .wheel(color)
    }
    return nil
  }
}

extension RGBA {
  /// Pushes the color away from its own gray by `factor` (1 = unchanged), clamped.
  func saturated(_ factor: Double) -> RGBA {
    let gray = 0.3 * red + 0.59 * green + 0.11 * blue
    func f(_ c: Double) -> Double { min(1, max(0, gray + (c - gray) * factor)) }
    return RGBA(red: f(red), green: f(green), blue: f(blue), alpha: alpha)
  }
}
