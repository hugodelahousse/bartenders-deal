import RecipeKit
import SwiftUI

/// Stand-in artwork, drawn in code so it's deterministic and needs no assets.
///
/// The three keys span the styles still on the table in #13, so every component is checked
/// against the worst case, not just the flattering one:
/// - `.low`: black frame, one warm lamp upper left (photo-real Low Light).
/// - `.mid`: teal and amber mid-tones (painterly).
/// - `.high`: light paper ground (ink-and-wash). Hardest case for light text.
public struct PlaceholderArt: Hashable, Sendable {
  public enum Key: String, CaseIterable, Sendable {
    case low, mid, high
  }

  public enum Glass: String, CaseIterable, Sendable {
    case rocks, coupe, highball, mug

    var symbol: String {
      switch self {
      case .rocks: "cube.fill"
      case .coupe: "wineglass.fill"
      case .highball: "waterbottle.fill"
      case .mug: "mug.fill"
      }
    }
  }

  public var key: Key
  public var glass: Glass
  /// Color of the drink.
  public var liquid: RGBA
  /// When set (and `key` is `.low`), the drink is drawn procedurally from its recipe instead
  /// (`Procedural/`, #31).
  public var drink: ProceduralDrink? {
    get {
      switch drinkSource {
      case .recipe(let recipe): ProceduralDrink(recipe: recipe)
      case .drink(let drink): drink
      case nil: nil
      }
    }
    set { drinkSource = newValue.map(DrinkSource.drink) }
  }

  private enum DrinkSource: Hashable, Sendable {
    case recipe(Recipe)
    case drink(ProceduralDrink)
  }

  private var drinkSource: DrinkSource?

  /// Placeholder art for a recipe, deriving the procedural drink only when it is needed.
  public init(recipe: Recipe) {
    self.init(seed: recipe.id)
    glass = Glass(recipe.glass)
    drinkSource = .recipe(recipe)
  }

  public init(key: Key = .low, glass: Glass = .rocks, liquid: RGBA = Liquids.negroni) {
    self.key = key
    self.glass = glass
    self.liquid = liquid
  }

  /// Stable pseudo-random art for a name (no `Hasher`: it's seeded per launch).
  public init(seed: String, key: Key = .low) {
    let hash = seed.unicodeScalars.reduce(UInt32(5381)) { ($0 &* 33) &+ $1.value }
    self.key = key
    glass = Glass.allCases[Int(hash % UInt32(Glass.allCases.count))]
    liquid = Liquids.all[Int((hash / 7) % UInt32(Liquids.all.count))]
  }

  public enum Liquids {
    public static let negroni = RGBA(hex: 0xB3261E)
    public static let lastWord = RGBA(hex: 0xC8D27A)
    public static let espresso = RGBA(hex: 0x3B2416)
    public static let daiquiri = RGBA(hex: 0xE8E2B0)
    public static let oldFashioned = RGBA(hex: 0xC27424)
    static let all = [negroni, lastWord, espresso, daiquiri, oldFashioned]
  }
}

struct PlaceholderArtView: View {
  let art: PlaceholderArt

  var body: some View {
    if let drink = art.drink, art.key == .low {
      ProceduralDrinkView(drink: drink)
    } else {
      symbolArt
    }
  }

  private var symbolArt: some View {
    GeometryReader { proxy in
      let size = proxy.size
      let glassSize = min(size.width * 0.42, size.height * 0.36)
      ZStack {
        ground
        // The lamp: one warm light, upper left.
        RadialGradient(
          colors: [lamp.opacity(lampStrength), .clear], center: .init(x: 0.15, y: 0.05),
          startRadius: 0, endRadius: max(size.width, size.height) * 0.9)
        // Bar top the glass stands on.
        LinearGradient(
          colors: [.clear, surface], startPoint: .init(x: 0.5, y: 0.6), endPoint: .bottom)
        Image(systemName: art.glass.symbol)
          .resizable()
          .scaledToFit()
          .frame(width: glassSize, height: glassSize)
          .foregroundStyle(
            LinearGradient(
              colors: [art.liquid.color, art.liquid.color.mix(with: .black, by: 0.45)],
              startPoint: .topLeading, endPoint: .bottomTrailing)
          )
          .shadow(color: lamp.opacity(0.35), radius: glassSize * 0.15, x: -4, y: -4)
          .position(x: size.width * 0.5, y: size.height * 0.5)
      }
    }
    .clipped()
    .accessibilityHidden(true)
  }

  @ViewBuilder private var ground: some View {
    switch art.key {
    case .low:
      Color.black
    case .mid:
      LinearGradient(
        colors: [Color(rgb: 0x173A43), Color(rgb: 0x0D131A)], startPoint: .top,
        endPoint: .bottom)
    case .high:
      LinearGradient(
        colors: [Color(rgb: 0xF7F0E3), Color(rgb: 0xE9DDC7)], startPoint: .top,
        endPoint: .bottom)
    }
  }

  private var lamp: Color {
    art.key == .high ? Color(rgb: 0xFFE2B8) : Theme.Colors.accent.color
  }

  private var lampStrength: Double {
    switch art.key {
    case .low: 0.28
    case .mid: 0.4
    case .high: 0.9
    }
  }

  private var surface: Color {
    switch art.key {
    case .low: Color(rgb: 0x2A1608).opacity(0.9)
    case .mid: Color(rgb: 0x3A2A18).opacity(0.8)
    case .high: Color(rgb: 0xD9C6A5)
    }
  }
}

extension Color {
  init(rgb: UInt32) { self = RGBA(hex: rgb).color }
}
