import CatalogKit
import Foundation

/// What a catalog item's art shows: a generic vessel or a piece of produce, its contents, cap and
/// label. Drawn by `CatalogArtRenderer` in the plates' print styles. Also part of the cache key,
/// so a change to an item's look redraws it.
///
/// The art is original and generic: shapes come from the kind of thing (a spirit bottle, a
/// bitters bottle, a swing-top), labels carry a generic word ("GIN", "APERITIVO"), never a
/// product's name or livery.
public struct CatalogArtSpec: Hashable, Codable, Sendable {
  public enum Subject: Hashable, Codable, Sendable {
    case vessel(Vessel)
    case produce(Produce)
  }

  /// Generic containers, each a lathe profile (`VesselShape`).
  public enum Vessel: String, Hashable, Codable, Sendable, CaseIterable {
    /// Straight spirit bottle, long neck: vodka, white rum, tequila.
    case tall
    /// Broad shoulders, short neck: gin, rye.
    case shouldered
    /// Short and wide: bourbon, aged rum, mezcal.
    case squat
    /// Rounded liqueur bottle.
    case round
    /// Wide, low decanter with a stopper: cognac, amaretto.
    case decanter
    /// Wine bottle, sloping shoulders: vermouth, sherry, wine.
    case wine
    /// Heavier wine shape with a foil neck: Champagne, prosecco.
    case sparkling
    /// Small bottle with an oversized paper label and a dasher.
    case bitters
    /// Swing-top bottle: syrups and cordials.
    case swingTop
    /// Small bottle: extracts, sauces, flower water.
    case vial
    /// Small soda bottle with a crown cap.
    case soda
    /// Long-neck beer bottle.
    case beer
    /// Milk bottle: cream, juices.
    case milk
    /// Wide jar with a lid: honey, cherries, olives, onions, sugar.
    case jar
    /// A tin: coconut cream.
    case can
    /// A coffee cup on a saucer.
    case cup
    /// A shallow bowl with a heap: salt, spices.
    case bowl
  }

  public enum Produce: String, Hashable, Codable, Sendable, CaseIterable {
    case lemon, lime, orange, grapefruit
    case pineapple, berries, passionFruit, grapes
    case mint, basil, ginger, celery, chili, cucumber
    case egg
  }

  public enum Cap: String, Hashable, Codable, Sendable {
    case screw, cork, stopper, foil, swing, dasher, crown, lid, none
  }

  /// What a jar or bowl holds besides (or instead of) liquid.
  public enum Contents: String, Hashable, Codable, Sendable {
    case cherries, olives, onions, cubes, heap, spices
  }

  public struct Label: Hashable, Codable, Sendable {
    /// A generic word, uppercase. Never a brand.
    public var word: String
    /// A stripe of spot ink across the label.
    public var band: PlateColor?

    public init(_ word: String, band: PlateColor? = nil) {
      self.word = word
      self.band = band
    }
  }

  /// A family of related silhouettes, paper cuts and illustrated marks.
  /// Independent of the lettering so a translated label keeps its design.
  enum Print: String, Codable, Sendable {
    case grain, juniper, cane, agave, malt, orchard, citrus, herb, berry, coffee, aperitif,
      fortified
  }
  var printStyle: Print?

  public var subject: Subject
  /// What's inside (liquid, cream, honey); nil for an empty or opaque vessel.
  public var liquid: PlateColor?
  /// How much the contents hide what's behind them: 0 clear, 1 opaque.
  public var opacity: Double
  /// Tinted glass (a green wine bottle, a brown beer bottle); nil is clear.
  public var glass: PlateColor?
  public var cap: Cap
  public var capColor: PlateColor
  public var label: Label?
  public var contents: Contents?
  /// The key ink: the glass and linework, picked by kind like the plates' (`risoInks`).
  public var ink: PlateColor

  public init(
    _ subject: Subject, liquid: PlateColor? = nil, opacity: Double = 0, glass: PlateColor? = nil,
    cap: Cap = .screw, capColor: PlateColor = CatalogInk.brass, label: Label? = nil,
    contents: Contents? = nil, ink: PlateColor = PlateColor(r: 0x3d, g: 0x55, b: 0x88)
  ) {
    self.subject = subject
    self.liquid = liquid
    self.opacity = opacity
    self.glass = glass
    self.cap = cap
    self.capColor = capColor
    self.label = label
    self.contents = contents
    self.ink = ink
  }
}

/// Spot inks and stock colours the catalog art uses (standard riso colours, as on the plates).
public enum CatalogInk {
  public static let paper = PlateColor("#efe7d9")
  /// The engraving's line on a dark ground (`engravedScene`'s light ink).
  public static let engraving = PlateColor("#e9e2d4")
  public static let brass = PlateColor("#d39a1e")
  public static let silver = PlateColor("#b9b4aa")
  public static let cork = PlateColor("#c8955a")
  public static let red = PlateColor("#f15060")
  public static let orange = PlateColor("#ff6c2f")
  public static let sunflower = PlateColor("#ffb511")
  public static let yellow = PlateColor("#ffe800")
  public static let green = PlateColor("#33c07a")
  public static let aqua = PlateColor("#5ec8e5")
  public static let blue = PlateColor("#6f8fd8")
  public static let purple = PlateColor("#a08ad0")
  public static let pink = PlateColor("#ff48b0")
  public static let brown = PlateColor("#925f52")
  public static let bottleGreen = PlateColor("#2f5a3a")
  public static let amberGlass = PlateColor("#7a4a18")
  public static let cobalt = PlateColor("#3d5aa8")
}

// MARK: - Catalog items

extension CatalogArtSpec {
  /// The art for a catalog item: its own entry in `byID`, else one made from its category.
  public init(item: CatalogItem) {
    if let known = Self.byID[item.id] {
      self = known
    } else {
      self = Self.fallback(item)
    }
    ink = Self.keyInk(item)
  }

  /// The same key inks the plates pick by base spirit.
  static func keyInk(_ item: CatalogItem) -> PlateColor {
    let s = (item.name + " " + item.subcategory).lowercased()
    func has(_ words: String...) -> Bool { words.contains { s.contains($0) } }
    if has("tequila", "mezcal", "agave") { return risoInks[1] }
    if has("vodka") { return risoInks[2] }
    if has("rum", "cachaça", "agricole", "caña") { return risoInks[3] }
    if has("whisk", "bourbon", "rye", "scotch") { return risoInks[6] }
    if has("cognac", "brandy", "calvados", "pisco") { return risoInks[5] }
    if item.category == .wine || item.category == .fortified { return risoInks[4] }
    return risoInks[0]
  }

  /// An item the table doesn't know yet: a vessel for its category, its colour from the plates'
  /// ingredient colours, its subcategory as the label.
  static func fallback(_ item: CatalogItem) -> Self {
    let word = Label(item.subcategory.uppercased())
    let colour = liquidColour(item.ingredients.first ?? item.name)
    switch item.category {
    case .spirit: return .init(.vessel(.tall), liquid: colour, label: word)
    case .liqueur:
      return .init(.vessel(.round), liquid: colour, opacity: 0.3, cap: .cork, label: word)
    case .bitters:
      return .init(.vessel(.bitters), liquid: colour, opacity: 0.6, cap: .dasher, label: word)
    case .amaro: return .init(.vessel(.tall), liquid: colour, opacity: 0.6, label: word)
    case .fortified, .wine:
      return .init(
        .vessel(.wine), liquid: colour, opacity: 0.4, cap: .foil, capColor: CatalogInk.red,
        label: word)
    case .syrup:
      return .init(.vessel(.swingTop), liquid: colour, opacity: 0.4, cap: .swing, label: word)
    case .juice: return .init(.vessel(.milk), liquid: colour, opacity: 0.7, cap: .lid, label: word)
    case .mixer:
      return .init(
        .vessel(.soda), liquid: colour, cap: .crown, capColor: CatalogInk.red, label: word)
    case .dairy:
      return .init(.vessel(.milk), liquid: CatalogInk.paper, opacity: 1, cap: .lid, label: word)
    case .produce, .pantry:
      return .init(.vessel(.jar), liquid: colour, opacity: 0.5, cap: .lid, label: word)
    }
  }

  /// An ingredient's colour in a drink, from the plates' table.
  static func liquidColour(_ name: String) -> PlateColor {
    ingredientColour(name) ?? PlateColor("#f1eee4")
  }

  private static func c(_ hex: String) -> PlateColor { PlateColor(hex) }

  /// Every bundled item's art. Words are generic: the kind of spirit, a style, a fruit.
  // swift-format-ignore
  static let byID: [CatalogItemID: CatalogArtSpec] = {
    typealias I = CatalogInk
    let clear = c("#f1eee4"), amber = c("#c27a2a"), whisky = c("#b0621e")
    func bottle(_ v: Vessel, _ liquid: PlateColor = clear, _ opacity: Double = 0, glass: PlateColor? = nil,
      cap: Cap = .screw, capColor: PlateColor = I.silver, label word: String, band: PlateColor? = nil,
      contents: Contents? = nil, print: Print? = nil) -> CatalogArtSpec {
      var spec = CatalogArtSpec(.vessel(v), liquid: liquid, opacity: opacity, glass: glass, cap: cap, capColor: capColor,
        label: Label(word, band: band), contents: contents)
      spec.printStyle = print
      return spec
    }
    func produce(_ p: Produce) -> CatalogArtSpec { .init(.produce(p), cap: .none) }
    return [
      // Spirits
      "cat.vodka": bottle(.tall, label: "VODKA", print: .grain),
      "cat.vodka.citrus": bottle(.tall, label: "CITRON", band: I.yellow, print: .grain),
      "cat.vodka.vanilla": bottle(.tall, c("#efe3c4"), 0.1, label: "VANILLA", band: I.cork, print: .grain),
      "cat.gin.london-dry": bottle(.shouldered, glass: I.aqua, cap: .cork, capColor: I.cork, label: "DRY GIN", band: I.blue, print: .juniper),
      "cat.gin.old-tom": bottle(.shouldered, c("#e8d08a"), 0.05, cap: .cork, capColor: I.cork, label: "OLD TOM", band: I.red, print: .juniper),
      "cat.rum.white": bottle(.tall, label: "RUM", band: I.aqua, print: .cane),
      "cat.rum.gold": bottle(.round, c("#d08a30"), 0.1, capColor: I.brass, label: "GOLD RUM", band: I.sunflower, print: .cane),
      "cat.rum.aged": bottle(.squat, c("#a85a1e"), 0.2, cap: .cork, capColor: I.cork, label: "AÑEJO", band: I.orange, print: .cane),
      "cat.rum.dark": bottle(.round, c("#4a1d0c"), 0.7, capColor: I.brass, label: "DARK RUM", band: I.red, print: .cane),
      "cat.rum.overproof": bottle(.tall, label: "OVERPROOF", band: I.red, print: .cane),
      "cat.rhum-agricole": bottle(.tall, cap: .cork, capColor: I.cork, label: "AGRICOLE", band: I.green, print: .cane),
      "cat.cachaca": bottle(.tall, label: "CACHAÇA", band: I.green, print: .cane),
      "cat.aguardiente": bottle(.tall, label: "CAÑA", band: I.red, print: .cane),
      "cat.tequila": bottle(.shouldered, cap: .cork, capColor: I.cork, label: "BLANCO", band: I.green, print: .agave),
      "cat.mezcal": bottle(.squat, cap: .cork, capColor: I.cork, label: "MEZCAL", band: I.orange, print: .agave),
      "cat.whiskey.bourbon": bottle(.squat, whisky, 0.2, cap: .cork, capColor: I.cork, label: "BOURBON", band: I.red, print: .malt),
      "cat.whiskey.rye": bottle(.shouldered, whisky, 0.2, cap: .cork, capColor: I.cork, label: "RYE", band: I.sunflower, print: .malt),
      "cat.whisky.scotch": bottle(.shouldered, amber, 0.1, capColor: I.brass, label: "SCOTCH", band: I.red, print: .malt),
      "cat.whisky.islay": bottle(.tall, whisky, 0.2, glass: I.bottleGreen, cap: .cork, capColor: I.cork, label: "ISLAY", band: I.sunflower, print: .malt),
      "cat.whiskey.irish": bottle(.round, amber, 0.1, capColor: I.brass, label: "IRISH", band: I.green, print: .malt),
      "cat.cognac": bottle(.decanter, c("#a85a1e"), 0.2, cap: .stopper, capColor: I.brass, label: "COGNAC", band: I.sunflower, print: .orchard),
      "cat.calvados": bottle(.round, amber, 0.1, cap: .cork, capColor: I.cork, label: "CALVADOS", band: I.green, print: .orchard),
      "cat.pisco": bottle(.tall, cap: .cork, capColor: I.cork, label: "PISCO", band: I.pink, print: .orchard),
      "cat.grappa": bottle(.wine, cap: .cork, capColor: I.cork, label: "GRAPPA", band: I.purple, print: .orchard),
      "cat.absinthe": bottle(.tall, c("#9cb33a"), 0.4, cap: .cork, capColor: I.cork, label: "ABSINTHE", band: I.green, print: .herb),
      "cat.pastis": bottle(.tall, c("#e0b040"), 0.3, capColor: I.blue, label: "PASTIS", band: I.yellow, print: .herb),
      // Liqueurs
      "cat.triple-sec": bottle(.decanter, cap: .stopper, capColor: I.orange, label: "TRIPLE SEC", band: I.orange, print: .citrus),
      "cat.curacao": bottle(.round, c("#e8901e"), 0.3, cap: .cork, capColor: I.cork, label: "CURAÇAO", band: I.orange, print: .citrus),
      "cat.blue-curacao": bottle(.round, c("#1f8fd8"), 0.4, cap: .cork, capColor: I.cork, label: "BLUE", band: I.blue, print: .citrus),
      "cat.maraschino": bottle(.wine, cap: .foil, capColor: I.red, label: "MARASCHINO", band: I.red, print: .berry),
      "cat.cherry-liqueur": bottle(.round, c("#9c0f2a"), 0.7, cap: .cork, capColor: I.cork, label: "CHERRY", band: I.red, print: .berry),
      "cat.apricot-liqueur": bottle(.round, c("#e8901e"), 0.4, cap: .cork, capColor: I.cork, label: "APRICOT", band: I.sunflower, print: .berry),
      "cat.peach-liqueur": bottle(.round, c("#e8b27a"), 0.3, cap: .cork, capColor: I.cork, label: "PEACH", band: I.orange, print: .berry),
      "cat.raspberry-liqueur": bottle(.round, c("#a3123a"), 0.6, cap: .cork, capColor: I.cork, label: "FRAMBOISE", band: I.pink, print: .berry),
      "cat.passion-fruit-liqueur": bottle(.tall, c("#f2a42a"), 0.4, capColor: I.purple, label: "PASSION", band: I.purple, print: .berry),
      "cat.sloe-gin": bottle(.shouldered, c("#8a1838"), 0.6, cap: .cork, capColor: I.cork, label: "SLOE GIN", band: I.purple, print: .juniper),
      "cat.apple-liqueur": bottle(.tall, c("#8fd14a"), 0.3, capColor: I.green, label: "SOUR APPLE", band: I.green, print: .orchard),
      "cat.limoncello": bottle(.tall, c("#f2e04a"), 0.7, cap: .cork, capColor: I.cork, label: "LIMONCELLO", band: I.yellow, print: .citrus),
      "cat.chartreuse.green": bottle(.round, c("#8fb03a"), 0.5, cap: .cork, capColor: I.cork, label: "HERBAL", band: I.green, print: .herb),
      "cat.chartreuse.yellow": bottle(.round, c("#e0c03a"), 0.4, cap: .cork, capColor: I.cork, label: "HERBAL", band: I.yellow, print: .herb),
      "cat.benedictine": bottle(.round, amber, 0.3, cap: .cork, capColor: I.red, label: "HERBAL", band: I.red, print: .herb),
      "cat.drambuie": bottle(.decanter, c("#c88a2a"), 0.3, cap: .stopper, capColor: I.brass, label: "HONEY", band: I.sunflower, print: .malt),
      "cat.galliano": bottle(.tall, c("#e9cf3c"), 0.4, capColor: I.brass, label: "ANISE", band: I.yellow, print: .herb),
      "cat.pimms": bottle(.shouldered, c("#7a2e18"), 0.6, capColor: I.red, label: "GIN CUP", band: I.red, print: .aperitif),
      "cat.coffee-liqueur": bottle(.round, c("#2b140c"), 0.9, capColor: I.red, label: "COFFEE", band: I.orange, print: .coffee),
      "cat.amaretto": bottle(.decanter, amber, 0.3, cap: .stopper, capColor: I.brass, label: "AMARETTO", band: I.red, print: .orchard),
      "cat.hazelnut-liqueur": bottle(.round, c("#b0702a"), 0.3, capColor: I.brass, label: "HAZELNUT", band: I.sunflower, print: .orchard),
      "cat.creme-de-cacao": bottle(.tall, cap: .cork, capColor: I.cork, label: "CACAO", band: I.brown, print: .coffee),
      "cat.creme-de-menthe": bottle(.tall, c("#2f9e57"), 0.4, cap: .cork, capColor: I.cork, label: "MENTHE", band: I.green, print: .herb),
      "cat.creme-de-violette": bottle(.tall, c("#8a7bb5"), 0.4, cap: .cork, capColor: I.cork, label: "VIOLETTE", band: I.purple, print: .herb),
      "cat.creme-de-cassis": bottle(.round, c("#4a1030"), 0.8, cap: .cork, capColor: I.cork, label: "CASSIS", band: I.purple, print: .berry),
      "cat.creme-de-mure": bottle(.round, c("#3a1030"), 0.8, cap: .cork, capColor: I.cork, label: "MÛRE", band: I.pink, print: .berry),
      "cat.irish-cream": bottle(.round, c("#c9a27a"), 1, capColor: I.brass, label: "IRISH CREAM", band: I.green, print: .malt),
      "cat.falernum": bottle(.tall, c("#efe6b8"), 0.2, capColor: I.green, label: "FALERNUM", band: I.green, print: .herb),
      "cat.allspice-dram": bottle(.round, c("#5a1e10"), 0.6, cap: .cork, capColor: I.cork, label: "ALLSPICE", band: I.orange, print: .herb),
      // Bitters
      "cat.bitters.aromatic": bottle(.bitters, c("#6b1a12"), 0.7, cap: .dasher, capColor: I.yellow, label: "BITTERS", band: I.yellow),
      "cat.bitters.amargo": bottle(.bitters, c("#6b1a12"), 0.7, cap: .dasher, capColor: I.red, label: "AMARGO", band: I.red),
      "cat.bitters.orange": bottle(.bitters, c("#d1702b"), 0.5, cap: .dasher, capColor: I.orange, label: "ORANGE", band: I.orange),
      "cat.bitters.peychauds": bottle(.bitters, c("#c01d2b"), 0.6, cap: .dasher, capColor: I.red, label: "ANISE", band: I.red),
      // Amari and aperitivi
      "cat.campari": bottle(.tall, c("#c0141f"), 0.6, capColor: I.silver, label: "APERITIVO", band: I.red, print: .aperitif),
      "cat.aperol": bottle(.tall, c("#f0561c"), 0.5, capColor: I.silver, label: "APERITIVO", band: I.orange, print: .aperitif),
      "cat.suze": bottle(.tall, c("#e9cf3c"), 0.3, capColor: I.yellow, label: "GENTIAN", band: I.yellow, print: .herb),
      "cat.fernet": bottle(.wine, c("#2a1a10"), 0.9, capColor: I.silver, label: "FERNET", band: I.green, print: .herb),
      "cat.amaro-nonino": bottle(.decanter, amber, 0.3, cap: .stopper, capColor: I.brass, label: "AMARO", band: I.sunflower, print: .herb),
      "cat.cynar": bottle(.tall, c("#3a1a10"), 0.9, capColor: I.green, label: "AMARO", band: I.green, print: .herb),
      "cat.averna": bottle(.round, c("#3a120a"), 0.9, capColor: I.brass, label: "AMARO", band: I.sunflower, print: .herb),
      // Fortified and wine
      "cat.vermouth.sweet": bottle(.wine, c("#6a1a18"), 0.8, capColor: I.red, label: "ROSSO", band: I.red, print: .fortified),
      "cat.vermouth.dry": bottle(.wine, c("#efe6b8"), 0.1, capColor: I.green, label: "DRY", band: I.green, print: .fortified),
      "cat.lillet-blanc": bottle(.round, c("#efd890"), 0.2, cap: .cork, capColor: I.cork, label: "BLANC", band: I.orange, print: .fortified),
      "cat.sherry": bottle(.wine, c("#d9b360"), 0.2, cap: .cork, capColor: I.cork, label: "SHERRY", band: I.sunflower, print: .fortified),
      "cat.port.tawny": bottle(.wine, c("#8a3a1a"), 0.7, glass: I.bottleGreen, cap: .cork, capColor: I.cork, label: "TAWNY", band: I.red, print: .fortified),
      "cat.champagne": bottle(.sparkling, c("#f0e2a6"), 0.1, glass: I.bottleGreen, cap: .foil, capColor: I.brass, label: "BRUT"),
      "cat.prosecco": bottle(.sparkling, c("#f0e2a6"), 0.1, glass: I.bottleGreen, cap: .foil, capColor: I.green, label: "PROSECCO"),
      "cat.wine.white": bottle(.wine, c("#efe0a0"), 0.1, cap: .foil, capColor: I.yellow, label: "BLANC"),
      "cat.wine.red": bottle(.wine, c("#6a1a18"), 0.9, glass: I.bottleGreen, cap: .foil, capColor: I.red, label: "ROUGE"),
      "cat.beer.lager": bottle(.beer, c("#e9b83e"), 0.3, glass: I.amberGlass, cap: .crown, capColor: I.red, label: "LAGER", band: I.red),
      // Syrups
      "cat.syrup.simple": bottle(.swingTop, cap: .swing, label: "SIMPLE"),
      "cat.syrup.demerara": bottle(.swingTop, c("#b0702a"), 0.4, cap: .swing, label: "DEMERARA", band: I.brown),
      "cat.syrup.honey": bottle(.swingTop, c("#e0a940"), 0.4, cap: .swing, label: "HONEY", band: I.sunflower),
      "cat.agave-nectar": bottle(.swingTop, c("#e0b050"), 0.4, cap: .swing, label: "AGAVE", band: I.green, print: .agave),
      "cat.grenadine": bottle(.swingTop, c("#9c0f2a"), 0.7, cap: .swing, label: "GRENADINE", band: I.red, print: .berry),
      "cat.orgeat": bottle(.swingTop, c("#f1ead8"), 0.8, cap: .swing, label: "ORGEAT", band: I.sunflower),
      "cat.syrup.raspberry": bottle(.swingTop, c("#b0143a"), 0.6, cap: .swing, label: "RASPBERRY", band: I.pink, print: .berry),
      "cat.syrup.passion-fruit": bottle(.swingTop, c("#f2a42a"), 0.5, cap: .swing, label: "PASSION", band: I.purple),
      "cat.donns-mix": bottle(.swingTop, c("#f0c070"), 0.6, cap: .swing, label: "SPICE MIX", band: I.orange),
      "cat.cordial.elderflower": bottle(.swingTop, c("#efe6b8"), 0.1, cap: .swing, label: "ELDERFLOWER", band: I.green),
      "cat.cordial.chamomile": bottle(.swingTop, c("#efe0a0"), 0.2, cap: .swing, label: "CHAMOMILE", band: I.yellow),
      // Juices
      "cat.juice.lemon": bottle(.milk, c("#f3edc0"), 0.5, cap: .lid, capColor: I.yellow, label: "LEMON", band: I.yellow, print: .citrus),
      "cat.juice.lime": bottle(.milk, c("#dfe8b0"), 0.5, cap: .lid, capColor: I.green, label: "LIME", band: I.green, print: .citrus),
      "cat.juice.orange": bottle(.milk, c("#f39a1e"), 0.85, cap: .lid, capColor: I.orange, label: "ORANGE", band: I.orange, print: .citrus),
      "cat.juice.grapefruit": bottle(.milk, c("#f2a08a"), 0.6, cap: .lid, capColor: I.pink, label: "GRAPEFRUIT", band: I.pink, print: .citrus),
      "cat.juice.pineapple": bottle(.milk, c("#f3d36b"), 0.8, cap: .lid, capColor: I.yellow, label: "PINEAPPLE", band: I.yellow),
      "cat.juice.cranberry": bottle(.milk, c("#c41e3a"), 0.6, cap: .lid, capColor: I.red, label: "CRANBERRY", band: I.red, print: .berry),
      "cat.juice.sugar-cane": bottle(.milk, c("#c9c48a"), 0.5, cap: .lid, capColor: I.green, label: "CANE", band: I.green),
      "cat.puree.passion-fruit": bottle(.jar, c("#f2a42a"), 0.9, cap: .lid, capColor: I.purple, label: "PASSION", band: I.purple),
      "cat.puree.white-peach": bottle(.jar, c("#f6d6ae"), 0.9, cap: .lid, capColor: I.orange, label: "PEACH", band: I.orange),
      "cat.juice.tomato": bottle(.milk, c("#b0261c"), 1, cap: .lid, capColor: I.red, label: "TOMATO", band: I.green),
      // Mixers
      "cat.soda-water": bottle(.soda, cap: .crown, capColor: I.blue, label: "SODA", band: I.blue),
      "cat.ginger-beer": bottle(.beer, c("#e7d6a0"), 0.5, glass: I.amberGlass, cap: .crown, capColor: I.sunflower, label: "GINGER", band: I.sunflower),
      "cat.ginger-ale": bottle(.soda, c("#e7c070"), 0.2, cap: .crown, capColor: I.green, label: "GINGER ALE", band: I.green),
      "cat.cola": bottle(.soda, c("#3b1a10"), 0.9, cap: .crown, capColor: I.red, label: "COLA", band: I.red),
      "cat.grapefruit-soda": bottle(.soda, c("#f3c9b8"), 0.3, cap: .crown, capColor: I.pink, label: "POMELO", band: I.pink, print: .citrus),
      "cat.tonic-water": bottle(.soda, cap: .crown, capColor: I.yellow, label: "TONIC", band: I.yellow),
      "cat.lemon-lime-soda": bottle(.soda, glass: I.green, cap: .crown, capColor: I.green, label: "LEMON LIME", band: I.yellow, print: .citrus),
      "cat.water": bottle(.tall, capColor: I.aqua, label: "WATER", band: I.aqua),
      // Dairy and eggs
      "cat.cream": bottle(.milk, c("#f5efe0"), 1, cap: .lid, capColor: I.blue, label: "CREAM", band: I.blue),
      "cat.coconut-cream": bottle(.can, cap: .none, label: "COCONUT", band: I.green),
      "cat.milk": bottle(.milk, c("#fbf8f0"), 1, cap: .lid, capColor: I.aqua, label: "MILK", band: I.aqua),
      "cat.butter": bottle(.jar, c("#f3dc8a"), 1, cap: .lid, capColor: I.yellow, label: "BUTTER", band: I.yellow),
      "cat.egg": produce(.egg),
      // Produce
      "cat.lemon": produce(.lemon), "cat.lime": produce(.lime), "cat.orange": produce(.orange),
      "cat.grapefruit": produce(.grapefruit), "cat.pineapple": produce(.pineapple),
      "cat.berries": produce(.berries), "cat.passion-fruit": produce(.passionFruit),
      "cat.grapes": produce(.grapes), "cat.mint": produce(.mint), "cat.basil": produce(.basil),
      "cat.ginger": produce(.ginger), "cat.celery": produce(.celery), "cat.chili": produce(.chili),
      "cat.cucumber": produce(.cucumber),
      // Pantry
      "cat.sugar": bottle(.jar, cap: .lid, capColor: I.blue, label: "SUGAR", band: I.blue, contents: .cubes),
      "cat.honey": bottle(.jar, c("#e0a940"), 0.5, cap: .lid, capColor: I.sunflower, label: "HONEY", band: I.sunflower),
      "cat.marmalade": bottle(.jar, c("#e8901e"), 0.9, cap: .lid, capColor: I.red, label: "MARMALADE", band: I.orange),
      "cat.salt": .init(.vessel(.bowl), liquid: I.paper, cap: .none, contents: .heap),
      "cat.spices": .init(.vessel(.bowl), liquid: c("#a2552c"), cap: .none, contents: .spices),
      "cat.coffee": .init(.vessel(.cup), liquid: c("#2a160d"), opacity: 1, cap: .none),
      "cat.worcestershire": bottle(.vial, c("#3a1a0a"), 0.9, capColor: I.red, label: "SAUCE", band: I.red),
      "cat.hot-sauce": bottle(.vial, c("#d1302b"), 0.9, capColor: I.green, label: "HOT", band: I.green),
      "cat.orange-flower-water": bottle(.vial, glass: I.cobalt, cap: .cork, capColor: I.cork, label: "FLORAL", band: I.blue),
      "cat.vanilla-extract": bottle(.vial, c("#4a2a12"), 0.8, cap: .cork, capColor: I.cork, label: "VANILLA", band: I.brown),
      "cat.cocktail-cherries": bottle(.jar, c("#6a0a1a"), 0.5, cap: .lid, capColor: I.red, label: "CHERRIES", band: I.red, contents: .cherries),
      "cat.olives": bottle(.jar, c("#c9c48a"), 0.2, cap: .lid, capColor: I.green, label: "OLIVES", band: I.green, contents: .olives),
      "cat.cocktail-onions": bottle(.jar, c("#e8e4cf"), 0.2, cap: .lid, capColor: I.purple, label: "ONIONS", band: I.purple, contents: .onions),
    ]
  }()
}
