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
