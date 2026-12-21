import SwiftUI

/// An sRGB color token. Kept as numbers (not just a `Color`) so tests can check contrast.
public struct RGBA: Hashable, Sendable {
  public let red: Double
  public let green: Double
  public let blue: Double
  public let alpha: Double

  public init(hex: UInt32, alpha: Double = 1) {
    red = Double((hex >> 16) & 0xFF) / 255
    green = Double((hex >> 8) & 0xFF) / 255
    blue = Double(hex & 0xFF) / 255
    self.alpha = alpha
  }

  public init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
    self.red = red
    self.green = green
    self.blue = blue
    self.alpha = alpha
  }

  public func opacity(_ alpha: Double) -> RGBA {
    RGBA(red: red, green: green, blue: blue, alpha: alpha)
  }

  public var color: Color { Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha) }

  /// Linear mix toward `other` by `amount` (0 = self). Keeps this color's alpha.
  func mix(_ other: RGBA, _ amount: Double) -> RGBA {
    RGBA(
      red: red + (other.red - red) * amount, green: green + (other.green - green) * amount,
      blue: blue + (other.blue - blue) * amount, alpha: alpha)
  }

  /// This color composited over an opaque `background`.
  public func over(_ background: RGBA) -> RGBA {
    RGBA(
      red: red * alpha + background.red * (1 - alpha),
      green: green * alpha + background.green * (1 - alpha),
      blue: blue * alpha + background.blue * (1 - alpha))
  }

  /// WCAG 2.x relative luminance.
  public var luminance: Double {
    func channel(_ c: Double) -> Double {
      c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * channel(red) + 0.7152 * channel(green) + 0.0722 * channel(blue)
  }

  /// WCAG contrast ratio of this color (composited over `background`) against `background`.
  public func contrast(on background: RGBA) -> Double {
    let fg = over(background).luminance
    let bg = background.luminance
    return (max(fg, bg) + 0.05) / (min(fg, bg) + 0.05)
  }
}

/// Raw palette of direction C · Low Light. Views use the semantic roles in `Theme.Colors`,
/// never these directly.
public enum Palette {
  /// True black, OLED. The page.
  public static let black = RGBA(hex: 0x000000)
  /// Warm near-black. Raised surfaces that must not be glass (sheets, grouped rows).
  public static let ink = RGBA(hex: 0x0A0806)
  /// Warm off-white. All primary text.
  public static let text = RGBA(hex: 0xF5EFE6)
  /// The lamp. Eyebrows, quantities, the one warm word in a title.
  public static let tungsten = RGBA(hex: 0xFFB46B)
  /// The flame. Primary action and "on" state only.
  public static let ember = RGBA(hex: 0xFF7A1A)
  /// Text on ember.
  public static let char = RGBA(hex: 0x1A0B00)
  /// Destructive/error. Warm red that sits with the palette.
  public static let flare = RGBA(hex: 0xFF5A4E)
}

/// Raw palette of the riso skin: Riso's own spot inks (the drums a risograph prints with) and
/// the plates' paper. Views use `Theme.Colors`, never these directly.
public enum RisoPalette {
  /// The riso plates' paper stock. All primary text.
  public static let paper = RGBA(hex: 0xEFE7D9)
  /// Off-black with a cool cast, like soy ink on dark stock. Raised surfaces.
  public static let stock = RGBA(hex: 0x0E0D12)
  /// Riso Yellow. Eyebrows, quantities: the accent.
  public static let yellow = RGBA(hex: 0xFFE800)
  /// Riso Fluorescent Pink. Only the offset ink under big titles.
  public static let fluorescentPink = RGBA(hex: 0xFF48B0)
  /// Riso Bright Red. Destructive and errors.
  public static let brightRed = RGBA(hex: 0xF15060)
}
