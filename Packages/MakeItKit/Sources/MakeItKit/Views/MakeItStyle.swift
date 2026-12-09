import SwiftUI

/// Low Light tokens for the Live Activity. The extension doesn't link AppFeatures (SwiftData,
/// art catalog), so the few values it needs are mirrored here; `MakeItStyleTests` in AppFeatures
/// checks they still match `Palette`.
public enum MakeItStyle {
  public static let ink: UInt32 = 0x0A0806
  public static let text: UInt32 = 0xF5EFE6
  public static let tungsten: UInt32 = 0xFFB46B
  public static let ember: UInt32 = 0xFF7A1A
  public static let char: UInt32 = 0x1A0B00

  static var background: Color { Color(hex: ink) }
  static var primary: Color { Color(hex: text) }
  static var secondary: Color { Color(hex: text).opacity(0.62) }
  static var tertiary: Color { Color(hex: text).opacity(0.5) }
  static var accent: Color { Color(hex: tungsten) }
  static var action: Color { Color(hex: ember) }
  static var onAction: Color { Color(hex: char) }
  static var control: Color { Color(hex: text).opacity(0.14) }

  /// New York for names and numbers, as in the app.
  static func serif(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    .system(size: size, weight: weight, design: .serif)
  }

  static let eyebrow = Font.system(size: 11, weight: .semibold)
}

extension Color {
  init(hex: UInt32) {
    self.init(
      .sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
      blue: Double(hex & 0xFF) / 255)
  }
}
