import CoreGraphics
import Foundation

extension CGContext {
  /// A bitmap context whose pixels start clear. `CGContext(data: nil, …)` allocates its own
  /// memory but doesn't promise to zero it, and `clear` on a context that has never been drawn
  /// in doesn't reliably either: on a cold launch, while plates render and free big bitmaps, a
  /// new context could start out holding pieces of an earlier render (#164: plate pixels in
  /// the window's paper tile, as bands). So the bytes are zeroed by hand. Every bitmap the
  /// renderer makes comes from here.
  static func bitmap(
    width: Int, height: Int, space: CGColorSpace, bitmapInfo: UInt32, bytesPerRow: Int = 0
  ) -> CGContext? {
    guard
      let ctx = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
        space: space, bitmapInfo: bitmapInfo),
      let data = ctx.data
    else { return nil }
    memset(data, 0, ctx.bytesPerRow * height)
    return ctx
  }
}
