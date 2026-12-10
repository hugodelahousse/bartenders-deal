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
