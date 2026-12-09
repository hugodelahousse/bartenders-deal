import SwiftUI

enum BookMaterials {
  enum Material: String {
    case coverFront = "cover-front"
    case coverSpine = "cover-spine"
    case pagePaper = "page-paper"
    case foreEdge = "fore-edge"
  }

  static let paperHighlight = RGBA(hex: 0x35231A)
  static let paperInk = RGBA(hex: 0xEADBC8)
  static let paperMutedInk = RGBA(hex: 0xCCAF90)

  @ViewBuilder static func surface(_ material: Material) -> some View {
    switch material {
    case .pagePaper:
      RadialGradient(
        colors: [paperHighlight.color, RGBA(hex: 0x19120E).color, .dsSurface],
        center: .init(x: 0.12, y: 0.08), startRadius: 0, endRadius: 610
      )
      .overlay { fibers }
    case .coverFront:
      RadialGradient(
        colors: [RGBA(hex: 0x59312B).color, RGBA(hex: 0x2A1715).color, .dsSurface],
        center: .topLeading, startRadius: 0, endRadius: 510
      )
      .overlay { fibers }
    case .coverSpine:
      LinearGradient(
        colors: [RGBA(hex: 0x13100D).color, RGBA(hex: 0x59402C).color, .clear],
        startPoint: .leading, endPoint: .trailing
      )
    case .foreEdge:
      LinearGradient(
        colors: [RGBA(hex: 0x614632).color, RGBA(hex: 0x322118).color, .dsSurface],
        startPoint: .topLeading, endPoint: .bottomTrailing
      )
    }
  }

  private static var fibers: some View {
    Canvas { context, size in
      var warm = Path()
      var shadow = Path()
      for index in 0..<240 {
        let x = size.width * Double((index * 317) % 997) / 997
        let y = size.height * Double((index * 499) % 991) / 991
        let length = Double(2 + (index * 7) % 9)
        let start = CGPoint(x: x, y: y)
        let end = CGPoint(x: x + length, y: y + Double(index % 3 - 1))
        if index.isMultiple(of: 3) {
          warm.move(to: start)
          warm.addLine(to: end)
        } else {
          shadow.move(to: start)
          shadow.addLine(to: end)
        }
      }
      context.stroke(warm, with: .color(paperMutedInk.color.opacity(0.11)), lineWidth: 0.5)
      context.stroke(shadow, with: .color(.black.opacity(0.3)), lineWidth: 1)
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}
