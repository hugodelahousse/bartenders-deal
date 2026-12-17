import CocktailPlates
import SwiftUI

/// Type styles. In Low Light, two system faces only:
/// - New York (`.serif`): names and numbers, the "voice" of the bar.
/// - SF Pro (`.default`): everything you read to operate the app.
///
/// The riso skin sets names and numbers in the plates' condensed face (caps, with an offset
/// second ink under the big ones) and small labels in their mono; what you read stays SF.
/// `.textStyle(_:)` picks the skin's version of a style.
///
/// Every style scales with Dynamic Type relative to a system text style, so `.display` at the
/// default size is 50 pt and grows like `.largeTitle` does.
public struct TextStyle: Sendable {
  public enum Face: Sendable {
    case newYork
    case sfPro
    /// Big Shoulders Display 800 (riso titles), from CocktailPlates.
    case condensed
    /// IBM Plex Mono (riso labels), from CocktailPlates.
    case mono

    var design: Font.Design { self == .newYork ? .serif : .default }
  }

  /// What a style is for, so a skin can swap it for its own version.
  public enum Role: Sendable {
    case displayLarge, display, recipeTitle, title, title2, cardTitle, lede, quantity, stepNumber
    case step, ingredient, body, button, label, meta, unit, eyebrow, caption
    case custom
  }

  public let face: Face
  public let size: CGFloat
  public let weight: Font.Weight
  public let relativeTo: Font.TextStyle
  public var italic = false
  /// Tracking in ems (0.1 = 10% of the point size), like the CSS `letter-spacing` in the spec.
  public var tracking: CGFloat = 0
  public var uppercase = false
  public var monospacedDigits = false
  /// Line height as a multiple of the size; nil keeps the font's own.
  public var lineHeight: CGFloat?
  public var role: Role = .custom
  /// Print `Colors.misregister` a hair off the text, like a second riso drum.
  public var misregister = false

  public init(
    _ face: Face, _ size: CGFloat, _ weight: Font.Weight = .regular,
    relativeTo: Font.TextStyle, italic: Bool = false, tracking: CGFloat = 0,
    uppercase: Bool = false, monospacedDigits: Bool = false, lineHeight: CGFloat? = nil,
    role: Role = .custom, misregister: Bool = false
  ) {
    self.face = face
    self.size = size
    self.weight = weight
    self.relativeTo = relativeTo
    self.italic = italic
    self.tracking = tracking
    self.uppercase = uppercase
    self.monospacedDigits = monospacedDigits
    self.lineHeight = lineHeight
    self.role = role
    self.misregister = misregister
  }

  /// Font at a given (already scaled) size.
  public func font(size: CGFloat) -> Font {
    var font: Font =
      switch face {
      case .newYork, .sfPro: .system(size: size, weight: weight, design: face.design)
      case .condensed: Font(PlateTypeface.condensed.font(size: size))
      case .mono: Font(PlateTypeface.mono.font(size: size))
      }
    if italic { font = font.italic() }
    if monospacedDigits { font = font.monospacedDigit() }
    return font
  }
}

extension TextStyle {
  // MARK: New York

  /// Onboarding's big headline. NY 50.
  public static let displayLarge = TextStyle(
    .newYork, 50, relativeTo: .largeTitle, tracking: -0.01, lineHeight: 1.0, role: .displayLarge)
  /// Recipe name over its art on the detail screen. NY 40.
  public static let recipeTitle = TextStyle(
    .newYork, 40, relativeTo: .largeTitle, tracking: -0.01, lineHeight: 1.0, role: .recipeTitle)
  /// Screen title ("Good evening"). NY 40.
  public static let display = TextStyle(
    .newYork, 40, relativeTo: .largeTitle, tracking: -0.01, lineHeight: 1.0, role: .display)
  /// Hero card title. NY 36.
  public static let title = TextStyle(
    .newYork, 36, relativeTo: .title, lineHeight: 1.0, role: .title)
  /// Section titles and empty-state titles. NY 26.
  public static let title2 = TextStyle(.newYork, 26, relativeTo: .title2, role: .title2)
  /// Compact card title. NY 21.
  public static let cardTitle = TextStyle(
    .newYork, 21, relativeTo: .title3, lineHeight: 1.05, role: .cardTitle)
  /// Recipe description, tasting notes. NY italic 16.
  public static let lede = TextStyle(
    .newYork, 16, relativeTo: .callout, italic: true, lineHeight: 1.4, role: .lede)
  /// Ingredient quantity. NY 22, tabular figures so columns line up.
  public static let quantity = TextStyle(
    .newYork, 22, relativeTo: .title3, monospacedDigits: true, role: .quantity)

  /// Method step numeral. NY 34, tungsten.
  public static let stepNumber = TextStyle(
    .newYork, 34, relativeTo: .title, monospacedDigits: true, role: .stepNumber)

  // MARK: SF Pro

  /// Method step, read at arm's length behind a bar. SF 22, a size up from body.
  public static let step = TextStyle(.sfPro, 22, relativeTo: .title3, lineHeight: 1.3, role: .step)

  /// Ingredient name. SF 19 medium.
  public static let ingredient = TextStyle(
    .sfPro, 19, .medium, relativeTo: .body, role: .ingredient)
  /// Body copy, method steps. SF 17.
  public static let body = TextStyle(.sfPro, 17, relativeTo: .body, lineHeight: 1.35, role: .body)
  /// Primary button label. SF 18 semibold.
  public static let button = TextStyle(.sfPro, 18, .semibold, relativeTo: .body, role: .button)
  /// Chips, segmented control, secondary buttons. SF 15 semibold.
  public static let label = TextStyle(.sfPro, 15, .semibold, relativeTo: .subheadline, role: .label)
  /// Meta lines ("Stirred · 3 ingredients · 3 min"). SF 14 medium.
  public static let meta = TextStyle(.sfPro, 14, .medium, relativeTo: .footnote, role: .meta)
  /// Unit after a quantity ("ml"). SF 13 semibold.
  public static let unit = TextStyle(.sfPro, 13, .semibold, relativeTo: .footnote, role: .unit)
  /// Eyebrow above a title ("STIRRED · ROCKS"). SF 12 semibold, caps, +10% tracking.
  public static let eyebrow = TextStyle(
    .sfPro, 12, .semibold, relativeTo: .caption, tracking: 0.1, uppercase: true, role: .eyebrow)
  /// Tab bar and tiny captions. SF 11 semibold.
  public static let caption = TextStyle(
    .sfPro, 11, .semibold, relativeTo: .caption2, role: .caption)

  // MARK: Riso

  /// This style as `skin` sets it.
  public func skinned(_ skin: Skin) -> TextStyle {
    guard skin == .riso, let riso = Self.riso(role) else { return self }
    return riso
  }

  /// The riso versions: condensed caps for names and numbers, mono for small labels. Sizes run
  /// larger than New York's because the condensed face is narrow and its caps short.
  private static func riso(_ role: Role) -> TextStyle? {
    switch role {
    case .displayLarge:
      TextStyle(
        .condensed, 60, relativeTo: .largeTitle, uppercase: true, lineHeight: 0.9, role: role,
        misregister: true)
    case .recipeTitle:
      TextStyle(
        .condensed, 48, relativeTo: .largeTitle, uppercase: true, lineHeight: 0.9, role: role,
        misregister: true)
    case .display:
      TextStyle(
        .condensed, 50, relativeTo: .largeTitle, uppercase: true, lineHeight: 0.9, role: role,
        misregister: true)
    case .title:
      TextStyle(
        .condensed, 42, relativeTo: .title, uppercase: true, lineHeight: 0.92, role: role,
        misregister: true)
    case .title2:
      TextStyle(.condensed, 30, relativeTo: .title2, uppercase: true, lineHeight: 0.95, role: role)
    case .cardTitle:
      TextStyle(.condensed, 25, relativeTo: .title3, uppercase: true, lineHeight: 0.95, role: role)
    case .lede:
      TextStyle(.sfPro, 16, relativeTo: .callout, lineHeight: 1.4, role: role)
    case .quantity:
      TextStyle(.condensed, 27, relativeTo: .title3, monospacedDigits: true, role: role)
    case .stepNumber:
      TextStyle(
        .condensed, 42, relativeTo: .title, monospacedDigits: true, role: role, misregister: true)
    case .meta:
      TextStyle(.mono, 12.5, relativeTo: .footnote, tracking: 0.02, role: role)
    case .unit:
      TextStyle(.mono, 12, relativeTo: .footnote, role: role)
    case .eyebrow:
      TextStyle(.mono, 11.5, relativeTo: .caption, tracking: 0.12, uppercase: true, role: role)
    case .caption:
      TextStyle(.mono, 11, relativeTo: .caption2, tracking: 0.04, role: role)
    case .button:
      TextStyle(.condensed, 26, relativeTo: .body, tracking: 0.03, uppercase: true, role: role)
    case .step, .ingredient, .body, .label, .custom:
      nil
    }
  }

  /// Every style, for the gallery and tests.
  public static let all: [(name: String, style: TextStyle)] = [
    ("displayLarge", .displayLarge), ("display", .display), ("recipeTitle", .recipeTitle),
    ("title", .title),
    ("title2", .title2), ("cardTitle", .cardTitle), ("lede", .lede), ("quantity", .quantity),
    ("stepNumber", .stepNumber), ("ingredient", .ingredient), ("step", .step), ("body", .body),
    ("button", .button), ("label", .label),
    ("meta", .meta), ("unit", .unit), ("eyebrow", .eyebrow), ("caption", .caption),
  ]
}

extension View {
  /// Sets the font, tracking, case and line spacing of a `TextStyle`, scaled for Dynamic Type.
  public func textStyle(_ style: TextStyle) -> some View {
    modifier(TextStyleModifier(style: style))
  }
}

private struct TextStyleModifier: ViewModifier {
  let style: TextStyle
  @ScaledMetric private var size: CGFloat

  init(style: TextStyle) {
    self.style = style
    _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.relativeTo)
  }

  func body(content: Content) -> some View {
    // Reading the skin here redraws the text when the user switches style.
    let style = style.skinned(Skin.current)
    // Dynamic Type scales the base style's size; the skin's size scales by the same factor.
    let size = size * style.size / self.style.size
    content
      .font(style.font(size: size))
      .tracking(style.tracking * size)
      .textCase(style.uppercase ? .uppercase : nil)
      .lineSpacing(lineSpacing(style, size))
      .modifier(Misregistration(isOn: style.misregister, size: size))
  }

  /// Extra leading to reach `lineHeight`; SF/NY default leading is about 1.2× the size.
  private func lineSpacing(_ style: TextStyle, _ size: CGFloat) -> CGFloat {
    guard let lineHeight = style.lineHeight else { return 0 }
    return max(0, (lineHeight - 1.2) * size)
  }
}

/// A second ink a hair off the first: a hard, unblurred copy of the text in
/// `Colors.misregister`, behind it.
private struct Misregistration: ViewModifier {
  let isOn: Bool
  let size: CGFloat

  func body(content: Content) -> some View {
    if isOn {
      content.shadow(color: .misregister, radius: 0, x: size * 0.035, y: size * 0.025)
    } else {
      content
    }
  }
}
