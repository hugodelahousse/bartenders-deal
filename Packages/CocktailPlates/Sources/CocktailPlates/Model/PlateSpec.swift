import Foundation

/// Ice in the glass.
public enum PlateIce: String, Codable, Hashable, Sendable, CaseIterable {
  case none, cubes, block, sphere, crushed
}

/// Garnishes the renderer can draw.
public enum PlateGarnish: String, Codable, Hashable, Sendable, CaseIterable {
  case peel, twist
  case wheelOrange = "wheel-orange", wheelLemon = "wheel-lemon", wheelLime = "wheel-lime"
  case wheelGrapefruit = "wheel-grapefruit"
  case wedgeLime = "wedge-lime", wedgeLemon = "wedge-lemon", wedgeOrange = "wedge-orange"
  case wedgeGrapefruit = "wedge-grapefruit"
  case cherry, olives, onions, berry, mint, rosemary, celery, anise, beans

  var isWheel: Bool { rawValue.hasPrefix("wheel") }
  /// The fruit of a wheel or wedge: lime, lemon, orange, grapefruit.
  var citrus: String { String(rawValue.split(separator: "-").last ?? "") }
}

/// A drink, described for the renderer: glass, liquid, ice, garnish and the card's text.
/// Build one from a recipe with `PlateSpec(recipe:number:)`, then override any field.
public struct PlateSpec: Codable, Hashable, Sendable {
  /// A floated layer, from `at` (0–1 of the liquid's height) up to the surface.
  public struct Layer: Codable, Hashable, Sendable {
    public var at: Double
    public var color: PlateColor
    public init(at: Double, color: PlateColor) {
      self.at = at
      self.color = color
    }
  }
  /// A vertical colour stop, from the floor (0) to the surface (1).
  public struct Stop: Codable, Hashable, Sendable {
    public var at: Double
    public var color: PlateColor
    public init(_ at: Double, _ color: PlateColor) {
      self.at = at
      self.color = color
    }
  }

  /// The number in the card's top-left corner, e.g. "012". Empty for none.
  public var number: String
  /// The title. Also seeds the random generator: the same name always draws the same plate.
  public var name: String
  public var glass: PlateGlass
  /// Liquid level as a fraction of the bowl's height. Nil: the glass's default.
  public var fill: Double?
  public var color: PlateColor
  /// 0 is clear (ice and glass show through), 1 is fully opaque (cream, tomato). 0.9 and up
  /// draws as opaque.
  public var opacity: Double
  public var layer: Layer?
  public var gradient: [Stop]?
  public var ice: PlateIce
  /// Up to about three.
  public var garnish: [PlateGarnish]
  public var sparkling: Bool
  public var foam: Bool
  public var foamColor: PlateColor?
  /// Three drops of bitters on the foam.
  public var bitters: Bool
  public var salt: Bool
  /// Flecks of this colour in the salt rim (Tajín).
  public var spice: PlateColor?
  /// A gold band at the rim (always on for a Nick & Nora).
  public var gilded: Bool
  /// Footer lines: "Stirred", "Gin · Campari · Sweet vermouth".
  public var method: String
  public var notes: String
  /// The glass's name on the card, in place of the geometry's English label (the app sets it in
  /// French).
  public var glassLabel: String? = nil
  /// Riso only: the key ink for the glass and title.
  public var ink: PlateColor?

  public init(
    number: String = "", name: String, glass: PlateGlass, fill: Double? = nil,
    color: PlateColor, opacity: Double = 0, layer: Layer? = nil, gradient: [Stop]? = nil,
    ice: PlateIce = .none, garnish: [PlateGarnish] = [], sparkling: Bool = false,
    foam: Bool = false, foamColor: PlateColor? = nil, bitters: Bool = false, salt: Bool = false,
    spice: PlateColor? = nil, gilded: Bool = false, method: String = "", notes: String = "",
    ink: PlateColor? = nil
  ) {
    self.number = number
    self.name = name
    self.glass = glass
    self.fill = fill
    self.color = color
    self.opacity = opacity
    self.layer = layer
    self.gradient = gradient
    self.ice = ice
    self.garnish = garnish
    self.sparkling = sparkling
    self.foam = foam
    self.foamColor = foamColor
    self.bitters = bitters
    self.salt = salt
    self.spice = spice
    self.gilded = gilded
    self.method = method
    self.notes = notes
    self.ink = ink
  }

  /// Serving details shared by both print styles. Legacy specs still decode without it.
  var appearance: DrinkAppearance?

  /// Opaque drinks hide what's under the surface and never sparkle.
  var opaque: Bool { opacity >= 0.9 }

  /// The string the random generators are seeded from. The original renderer hashed the
  /// HTML-escaped name ("Tommy&#39;s Margarita"), so this does too: same name, same plate.
  var seedName: String {
    var out = ""
    for ch in (name.isEmpty ? "Untitled" : name).unicodeScalars {
      if "&<>\"'".unicodeScalars.contains(ch) {
        out += "&#\(ch.value);"
      } else {
        out.unicodeScalars.append(ch)
      }
    }
    return out
  }
}
