import SwiftUI

/// Type styles. Two system faces only:
/// - New York (`.serif`): names and numbers, the "voice" of the bar.
/// - SF Pro (`.default`): everything you read to operate the app.
///
/// Every style scales with Dynamic Type relative to a system text style, so `.display` at the
/// default size is 50 pt and grows like `.largeTitle` does.
public struct TextStyle: Sendable {
  public enum Face: Sendable {
    case newYork
    case sfPro

    var design: Font.Design { self == .newYork ? .serif : .default }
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

  public init(
    _ face: Face, _ size: CGFloat, _ weight: Font.Weight = .regular,
    relativeTo: Font.TextStyle, italic: Bool = false, tracking: CGFloat = 0,
    uppercase: Bool = false, monospacedDigits: Bool = false, lineHeight: CGFloat? = nil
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
  }

  /// Font at a given (already scaled) size.
  public func font(size: CGFloat) -> Font {
    var font = Font.system(size: size, weight: weight, design: face.design)
    if italic { font = font.italic() }
    if monospacedDigits { font = font.monospacedDigit() }
    return font
  }
}

extension TextStyle {
  // MARK: New York

  /// Recipe name on the detail screen. NY 50.
  public static let displayLarge = TextStyle(
    .newYork, 50, relativeTo: .largeTitle, tracking: -0.01, lineHeight: 1.0)
  /// Screen title ("Good evening"). NY 40.
  public static let display = TextStyle(
    .newYork, 40, relativeTo: .largeTitle, tracking: -0.01, lineHeight: 1.0)
  /// Hero card title. NY 36.
  public static let title = TextStyle(.newYork, 36, relativeTo: .title, lineHeight: 1.0)
  /// Section titles and empty-state titles. NY 26.
  public static let title2 = TextStyle(.newYork, 26, relativeTo: .title2)
  /// Compact card title. NY 21.
  public static let cardTitle = TextStyle(.newYork, 21, relativeTo: .title3, lineHeight: 1.05)
  /// Recipe description, tasting notes. NY italic 16.
  public static let lede = TextStyle(
    .newYork, 16, relativeTo: .callout, italic: true, lineHeight: 1.4)
  /// Ingredient quantity. NY 22, tabular figures so columns line up.
  public static let quantity = TextStyle(
    .newYork, 22, relativeTo: .title3, monospacedDigits: true)

  /// Method step numeral. NY 34, tungsten.
  public static let stepNumber = TextStyle(
    .newYork, 34, relativeTo: .title, monospacedDigits: true)

  // MARK: SF Pro

  /// Method step, read at arm's length behind a bar. SF 22, a size up from body.
  public static let step = TextStyle(.sfPro, 22, relativeTo: .title3, lineHeight: 1.3)

  /// Ingredient name. SF 19 medium.
  public static let ingredient = TextStyle(.sfPro, 19, .medium, relativeTo: .body)
  /// Body copy, method steps. SF 17.
  public static let body = TextStyle(.sfPro, 17, relativeTo: .body, lineHeight: 1.35)
  /// Primary button label. SF 18 semibold.
  public static let button = TextStyle(.sfPro, 18, .semibold, relativeTo: .body)
  /// Chips, segmented control, secondary buttons. SF 15 semibold.
  public static let label = TextStyle(.sfPro, 15, .semibold, relativeTo: .subheadline)
  /// Meta lines ("Stirred · 3 ingredients · 3 min"). SF 14 medium.
  public static let meta = TextStyle(.sfPro, 14, .medium, relativeTo: .footnote)
  /// Unit after a quantity ("ml"). SF 13 semibold.
  public static let unit = TextStyle(.sfPro, 13, .semibold, relativeTo: .footnote)
  /// Eyebrow above a title ("STIRRED · ROCKS"). SF 12 semibold, caps, +10% tracking.
  public static let eyebrow = TextStyle(
    .sfPro, 12, .semibold, relativeTo: .caption, tracking: 0.1, uppercase: true)
  /// Tab bar and tiny captions. SF 11 semibold.
  public static let caption = TextStyle(.sfPro, 11, .semibold, relativeTo: .caption2)

  /// Every style, for the gallery and tests.
  public static let all: [(name: String, style: TextStyle)] = [
    ("displayLarge", .displayLarge), ("display", .display), ("title", .title),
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
    content
      .font(style.font(size: size))
      .tracking(style.tracking * size)
      .textCase(style.uppercase ? .uppercase : nil)
      .lineSpacing(lineSpacing)
  }

  /// Extra leading to reach `lineHeight`; SF/NY default leading is about 1.2× the size.
  private var lineSpacing: CGFloat {
    guard let lineHeight = style.lineHeight else { return 0 }
    return max(0, (lineHeight - 1.2) * size)
  }
}
