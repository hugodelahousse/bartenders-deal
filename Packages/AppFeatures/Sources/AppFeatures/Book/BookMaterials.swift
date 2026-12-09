import SwiftUI

enum BookMaterials {
  static var paper: some View { Color.dsSurface }

  static var cover: some View {
    LinearGradient(
      colors: [Theme.Colors.accent.color.opacity(0.27), .dsSurface],
      startPoint: .topLeading, endPoint: .bottomTrailing
    )
    .background(Color.dsSurface)
  }
}
