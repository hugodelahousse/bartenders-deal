import SwiftUI
import UIKit

// Experimental (#22): painted-surface primitives for the skeuomorphic exploration. Not used by any
// shipping screen. See docs/skeuo/README.md.

/// Painted bitmaps bundled with this package (`Experimental/Resources`, @3x only).
enum Painted {
  /// PNGs load by bare name; JPEGs (opaque plates, sample art) need their extension.
  static func uiImage(_ name: String) -> UIImage? {
    UIImage(named: name, in: .module, compatibleWith: nil)
      ?? UIImage(named: name + ".jpg", in: .module, compatibleWith: nil)
  }

  static func image(_ name: String) -> Image {
    uiImage(name).map(Image.init(uiImage:)) ?? Image(systemName: "questionmark.square.dashed")
  }

  /// Width ÷ height, for caps that must keep their proportions.
  static func aspect(_ name: String) -> CGFloat {
    guard let size = uiImage(name)?.size, size.height > 0 else { return 1 }
    return size.width / size.height
  }
}

/// A painted panel stretched by 9-slice: the corners keep their size, the edges stretch along
/// one axis, the centre stretches both ways. Right for frames whose border has a fixed width
/// (the cabinet door) and whose centre is calm enough to stretch.
struct NineSlice: View {
  let name: String
  /// In points, measured on the @3x bitmap ÷ 3.
  let insets: EdgeInsets

  var body: some View {
    Painted.image(name)
      .resizable(capInsets: insets, resizingMode: .stretch)
      .accessibilityHidden(true)
  }
}

/// A painted capsule in three pieces: two end caps that scale *uniformly* with the control's
/// height, and a middle that stretches horizontally.
///
/// This is what makes painted controls survive Dynamic Type. A 9-slice keeps its caps at a fixed
/// size and stretches them vertically when the text grows, which smears detail painted into the
/// caps (an eyelet, a rivet). Here the caps grow with the height, so at AX sizes the control is
/// the same object, just bigger.
struct ThreeSlice: View {
  let left: String
  let middle: String
  let right: String

  var body: some View {
    HStack(spacing: 0) {
      Painted.image(left).resizable().aspectRatio(contentMode: .fit)
      Painted.image(middle).resizable()
      Painted.image(right).resizable().aspectRatio(contentMode: .fit)
    }
    .accessibilityHidden(true)
  }

  /// Leading and trailing room the caps take at a given height, for the label's padding.
  func capWidths(height: CGFloat) -> (leading: CGFloat, trailing: CGFloat) {
    (Painted.aspect(left) * height, Painted.aspect(right) * height)
  }
}

/// Pressed state for painted controls: the object travels away from the key light (down-right)
/// and its cast shadow shortens. With Reduce Motion, it only darkens.
struct PaintedPressStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    let pressed = configuration.isPressed
    configuration.label
      .shadow(
        color: .black.opacity(0.55), radius: pressed ? 1 : 3, x: pressed ? 1 : 2,
        y: pressed ? 1 : 3
      )
      .offset(x: pressed && !reduceMotion ? 1 : 0, y: pressed && !reduceMotion ? 1.5 : 0)
      .brightness(pressed ? -0.08 : 0)
      .animation(
        Theme.Motion.resolve(Theme.Motion.snappy, reduceMotion: reduceMotion), value: pressed)
  }
}
