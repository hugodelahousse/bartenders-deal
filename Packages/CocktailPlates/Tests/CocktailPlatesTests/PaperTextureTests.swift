import CoreGraphics
import Foundation
import Testing

@testable import CocktailPlates

/// The window's paper tile (#164): every pixel is the noise at the tile's opacity, nothing else.
@Suite struct PaperTextureTests {
  @Test func tileIsTheNoise() throws {
    let pixels = 120, scale = 3.0, opacity = 0.2
    let tile = PlateTexture.paper(pixels: pixels, scale: scale, opacity: opacity)
    let side = Double(pixels) / scale / 0.9
    let noise = PlateFilter.paper.cpuMask(
      box: CGRect(x: 0, y: 0, width: side, height: side), width: pixels, height: pixels)
    let data = try #require(tile.dataProvider?.data as Data?)
    #expect(tile.width == pixels && tile.height == pixels && tile.bytesPerRow == pixels * 4)
    // GPU vs CPU noise differs by a level or two; at 20% that's within one.
    let off = (0..<pixels * pixels).filter {
      abs(Int(data[$0 * 4 + 3]) - Int((Double(noise[$0]) * opacity).rounded())) > 1
    }
    #expect(off.isEmpty, "\(off.count) pixels aren't the noise")
  }

  @Test func bitmapsStartClear() throws {
    let ctx = try #require(
      CGContext.bitmap(
        width: 257, height: 129, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    let bytes = UnsafeRawBufferPointer(start: ctx.data, count: ctx.bytesPerRow * ctx.height)
    #expect(bytes.allSatisfy { $0 == 0 })
  }
}
