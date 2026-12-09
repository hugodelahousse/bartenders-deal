import SwiftUI

// Liquid Glass rules (spec: docs/art-direction/README.md, "Liquid Glass"):
// - Glass is for controls that float over content: nav buttons, chips, stepper, segmented
//   control, search, tab bar. Never for content (cards, rows, text blocks).
// - Glass is never tinted ember. The one opaque control is the primary action.
// - Group neighboring glass controls in a `GlassEffectContainer` so they blend and morph.

extension View {
  /// Interactive Liquid Glass in `shape`, the default treatment for every control.
  @ViewBuilder
  public func glassControl(in shape: some Shape = Capsule()) -> some View {
    if GlassRendering.isFlat {
      background {
        shape.fill(Color(rgb: 0x282420).opacity(0.6))
          .overlay { shape.stroke(.white.opacity(0.18), lineWidth: 0.5) }
      }
    } else {
      glassEffect(.regular.interactive(), in: shape)
    }
  }
}

/// Liquid Glass is drawn by the render server, so snapshot tests (no host app, no window)
/// capture nothing where it should be. Under XCTest, `glassControl` draws a flat stand-in with
/// the mockups' glass values instead, so snapshots still show where every control sits.
enum GlassRendering {
  static let isFlat = NSClassFromString("XCTestCase") != nil
}

/// The primary action: ember capsule with the app's only glow. One per screen at most.
public struct PrimaryActionStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  public init() {}

  public func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .textStyle(.button)
      .symbolVariant(.fill)
      .foregroundStyle(isEnabled ? Color.onAction : Color.textTertiary)
      .frame(maxWidth: .infinity, minHeight: Theme.Size.primaryButton)
      .padding(.horizontal, Theme.Space.xxl)
      .background {
        Capsule()
          .fill(isEnabled ? Color.action : Color.textPrimary.opacity(0.12))
          .overlay {
            // Lit from above, like the glass controls.
            Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 0.5).mask(
              LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .center))
          }
          .shadow(isEnabled ? Theme.Elevation.emberGlow : Theme.Elevation.none)
      }
      .contentShape(Capsule())
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
      .brightness(configuration.isPressed ? -0.06 : 0)
      .animation(Theme.Motion.snappy, value: configuration.isPressed)
  }
}

/// Secondary actions: glass capsule, primary text.
public struct SecondaryActionStyle: ButtonStyle {
  public init() {}

  public func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .textStyle(.label)
      .foregroundStyle(.textPrimary)
      .padding(.horizontal, Theme.Space.xl)
      .frame(minHeight: Theme.Size.iconButton)
      .glassControl()
      .contentShape(Capsule())
      .opacity(configuration.isPressed ? 0.8 : 1)
  }
}

/// Inline text action ("Clear filters", "See all"): tungsten label, no chrome.
public struct TextActionStyle: ButtonStyle {
  public init() {}

  public func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .textStyle(.label)
      .foregroundStyle(.accent)
      .frame(minHeight: Theme.Space.xxl)
      .contentShape(Rectangle())
      .opacity(configuration.isPressed ? 0.6 : 1)
  }
}

extension ButtonStyle where Self == TextActionStyle {
  public static var textAction: TextActionStyle { .init() }
}

extension ButtonStyle where Self == PrimaryActionStyle {
  public static var primaryAction: PrimaryActionStyle { .init() }
}

extension ButtonStyle where Self == SecondaryActionStyle {
  public static var secondaryAction: SecondaryActionStyle { .init() }
}

/// Round glass button with an SF Symbol: back, share, favorite. `isOn` turns the symbol ember
/// and filled (the "selected state" use of ember).
public struct GlassIconButton: View {
  let systemImage: String
  let label: String
  var isOn: Bool
  var size: CGFloat
  let action: () -> Void

  public init(
    _ label: String, systemImage: String, isOn: Bool = false,
    size: CGFloat = Theme.Size.iconButton, action: @escaping () -> Void
  ) {
    self.label = label
    self.systemImage = systemImage
    self.isOn = isOn
    self.size = size
    self.action = action
  }

  public var body: some View {
    Button(action: action) {
      Image(systemName: systemImage)
        .symbolVariant(isOn ? .fill : .none)
        .font(.system(size: size * 0.42, weight: .semibold))
        .foregroundStyle(isOn ? Color.action : Color.textPrimary)
        .contentTransition(.symbolEffect(.replace))
        .frame(width: size, height: size)
        .glassControl(in: Circle())
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
    .accessibilityAddTraits(isOn ? .isSelected : [])
  }
}

/// Bottom-pinned primary action over a fade into the page, as on the recipe detail.
extension View {
  public func primaryActionBar(
    _ title: String, systemImage: String? = nil, action: @escaping () -> Void
  ) -> some View {
    safeAreaInset(edge: .bottom, spacing: 0) {
      Button(action: action) {
        if let systemImage {
          Label(title, systemImage: systemImage)
        } else {
          Text(title)
        }
      }
      .buttonStyle(.primaryAction)
      .padding(.horizontal, Theme.Space.gutter)
      .padding(.top, Theme.Space.xxxl)
      .padding(.bottom, Theme.Space.s)
      .background {
        LinearGradient(
          stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.6)],
          startPoint: .top, endPoint: .bottom
        )
        .ignoresSafeArea()
        .allowsHitTesting(false)
      }
    }
  }
}

/// `GlassIconButton`'s look as a plain label, for a `Menu`. `isBusy` swaps the symbol for a spinner.
public struct GlassIconLabel: View {
  let systemImage: String
  var isBusy: Bool
  var size: CGFloat

  public init(systemImage: String, isBusy: Bool = false, size: CGFloat = Theme.Size.iconButton) {
    self.systemImage = systemImage
    self.isBusy = isBusy
    self.size = size
  }

  public var body: some View {
    Group {
      if isBusy {
        ProgressView()
      } else {
        Image(systemName: systemImage)
          .font(.system(size: size * 0.42, weight: .semibold))
          .foregroundStyle(Color.textPrimary)
      }
    }
    .frame(width: size, height: size)
    .glassControl(in: Circle())
    .contentShape(Circle())
  }
}
