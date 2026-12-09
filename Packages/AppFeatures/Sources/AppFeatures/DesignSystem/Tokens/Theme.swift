import SwiftUI

/// Design tokens for direction C · Low Light. Spec: docs/art-direction/README.md.
///
/// The direction is dark only: `.lowLightTheme()` pins the color scheme to dark, so these values
/// don't vary with the system appearance.
public enum Theme {
  /// Semantic color roles. Pick by role, not by look.
  public enum Colors {
    /// Page background. True black so artwork shadows dissolve into it.
    public static let background = Palette.black
    /// Opaque raised surface (sheets, grouped content). Glass is for controls, not content.
    public static let surface = Palette.ink
    /// Primary text: names, ingredient names, body.
    public static let textPrimary = Palette.text
    /// Secondary text: meta lines, descriptions, placeholders. 7.0:1 on black.
    public static let textSecondary = Palette.text.opacity(0.62)
    /// Tertiary text: units, disabled labels. 4.7:1 on black, keep it to short labels.
    public static let textTertiary = Palette.text.opacity(0.5)
    /// Warm accent text: eyebrows, quantities, the one italic word in a greeting.
    public static let accent = Palette.tungsten
    /// Primary action fill and "on" state (favorited, selected tab). Never decoration.
    public static let action = Palette.ember
    /// Text and icons on `action`.
    public static let onAction = Palette.char
    /// Selected chip / segment fill (cream) and the text on it.
    public static let selection = Palette.text
    public static let onSelection = Palette.black
    /// Hairlines between rows.
    public static let separator = Palette.text.opacity(0.12)
    /// Destructive actions and errors.
    public static let destructive = Palette.flare
    /// The color scrims fade to. Same as the page so art melts into it.
    public static let scrim = Palette.black
  }

  /// 4-pt grid.
  public enum Space {
    public static let xxs: CGFloat = 2
    public static let xs: CGFloat = 4
    public static let s: CGFloat = 8
    public static let m: CGFloat = 12
    public static let l: CGFloat = 16
    public static let xl: CGFloat = 20
    public static let xxl: CGFloat = 24
    public static let xxxl: CGFloat = 32
    public static let section: CGFloat = 40
    /// Leading/trailing inset of screen content and floating controls.
    public static let gutter: CGFloat = 16
    /// Inset of text blocks that sit directly on the page (detail body).
    public static let textInset: CGFloat = 20
    /// Gap between cards in a grid.
    public static let cardGap: CGFloat = 10
  }

  /// Corner radii. Shapes are always `.continuous`; controls are capsules.
  public enum Radius {
    public static let compactCard: CGFloat = 24
    public static let heroCard: CGFloat = 30
    /// Opaque sheets and grouped surfaces.
    public static let surface: CGFloat = 20
  }

  /// Hit targets and control heights.
  public enum Size {
    /// Glass icon buttons (nav, favorite). 44 pt minimum hit target.
    public static let iconButton: CGFloat = 44
    /// Large floating icon button on art (card favorite).
    public static let iconButtonLarge: CGFloat = 46
    /// Stepper, segmented control, chips, search field.
    public static let control: CGFloat = 40
    /// Primary call to action.
    public static let primaryButton: CGFloat = 58
    public static let heroCardHeight: CGFloat = 372
    public static let compactCardHeight: CGFloat = 178
    public static let detailHeroHeight: CGFloat = 520
  }

  /// Shadows and glow. Light comes from the art, so the UI barely casts shadows.
  public enum Elevation {
    /// The only glow in the app: under the primary action.
    public static let emberGlow = Shadow(color: Palette.ember.opacity(0.35), radius: 20, y: 0)
    /// Floating controls over content (tab bar, bottom CTA bar).
    public static let float = Shadow(color: Palette.black.opacity(0.5), radius: 15, y: 10)
    /// Legibility shadow under text on artwork, on top of the scrim.
    public static let textOnArt = Shadow(color: Palette.black.opacity(0.45), radius: 6, y: 1)
    public static let none = Shadow(color: Palette.black.opacity(0), radius: 0, y: 0)
  }

  public struct Shadow: Sendable {
    public let color: RGBA
    public let radius: CGFloat
    public let y: CGFloat
  }

  /// Motion. Quick and soft, like a dimmer. All of it collapses to a fade with Reduce Motion.
  public enum Motion {
    /// Taps: chips, toggles, steppers.
    public static let snappy = Animation.snappy(duration: 0.22)
    /// Content changes: filtering, unit switch, quantity scaling.
    public static let standard = Animation.smooth(duration: 0.35)
    /// Hero transitions (card → detail).
    public static let hero = Animation.spring(duration: 0.5, bounce: 0.12)
    /// Used instead of any of the above when Reduce Motion is on.
    public static let reduced = Animation.easeInOut(duration: 0.2)

    public static func resolve(_ animation: Animation, reduceMotion: Bool) -> Animation {
      reduceMotion ? reduced : animation
    }
  }
}

extension View {
  func shadow(_ shadow: Theme.Shadow) -> some View {
    self.shadow(color: shadow.color.color, radius: shadow.radius, x: 0, y: shadow.y)
  }
}

extension ShapeStyle where Self == Color {
  /// `Theme.Colors` as SwiftUI colors: `.foregroundStyle(.ds.textSecondary)` reads poorly, so
  /// these are flat: `.foregroundStyle(.textSecondary)`.
  public static var dsBackground: Color { Theme.Colors.background.color }
  public static var dsSurface: Color { Theme.Colors.surface.color }
  public static var textPrimary: Color { Theme.Colors.textPrimary.color }
  public static var textSecondary: Color { Theme.Colors.textSecondary.color }
  public static var textTertiary: Color { Theme.Colors.textTertiary.color }
  public static var accent: Color { Theme.Colors.accent.color }
  public static var action: Color { Theme.Colors.action.color }
  public static var onAction: Color { Theme.Colors.onAction.color }
  public static var selection: Color { Theme.Colors.selection.color }
  public static var onSelection: Color { Theme.Colors.onSelection.color }
  public static var hairline: Color { Theme.Colors.separator.color }
  public static var destructive: Color { Theme.Colors.destructive.color }
}

extension View {
  /// Applies direction C app-wide: dark only, black page, ember tint. Put it once at the root
  /// (AppRoot does) and on anything rendered outside it (previews, snapshot tests).
  public func lowLightTheme() -> some View {
    self
      .environment(\.colorScheme, .dark)
      .preferredColorScheme(.dark)
      .tint(.action)
      .foregroundStyle(.textPrimary)
      .background(Color.dsBackground.ignoresSafeArea())
  }
}
