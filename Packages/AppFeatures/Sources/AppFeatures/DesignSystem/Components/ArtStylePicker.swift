import SwiftUI

/// Picks the app's `ArtStyle` (Painted, Engraved, Riso). Put it in a `Menu` or context menu;
/// the whole app redraws in the new style, interface included.
public struct ArtStylePicker: View {
  @Bindable private var appearance = Appearance.shared

  public init() {}

  public var body: some View {
    Picker("Art Style", selection: $appearance.artStyle) {
      ForEach(ArtStyle.allCases) { style in
        Label(style.title, systemImage: style.systemImage).tag(style)
      }
    }
  }
}

/// The art style menu at the top of a tab: a glass palette button opening `ArtStylePicker`.
struct ArtStyleMenu: View {
  var body: some View {
    Menu {
      ArtStylePicker()
    } label: {
      GlassIconLabel(systemImage: "paintpalette")
    }
    .accessibilityLabel("Art Style")
  }
}

/// The art style as a small sheet, for places a menu can't open from (the Recipes title's
/// seven taps, `SecretTaps`). Picking a style redraws the app behind it; the sheet stays open
/// so you can compare.
struct ArtStyleSheet: View {
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      Form {
        ArtStylePicker()
          .pickerStyle(.inline)
          .labelsHidden()
      }
      .navigationTitle("Art Style")
      .navigationBarTitleDisplayMode(.inline)
      .accessibilityIdentifier("artStyle.sheet")
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done", systemImage: "checkmark") { dismiss() }
        }
      }
    }
    .presentationDetents([.height(260)])
  }
}

/// Counts quick taps toward a hidden gesture: `count` taps, each within `window` of the last.
/// A slower tap starts over, so ordinary taps never add up.
struct SecretTaps: Equatable {
  var count = 7
  var window: Duration = .seconds(2)
  private(set) var taps = 0
  private var last: ContinuousClock.Instant?

  /// Records a tap; `true` on the one that completes the gesture (the count then restarts).
  mutating func tap(at now: ContinuousClock.Instant) -> Bool {
    if let last, now - last <= window { taps += 1 } else { taps = 1 }
    last = now
    guard taps >= count else { return false }
    taps = 0
    last = nil
    return true
  }
}
