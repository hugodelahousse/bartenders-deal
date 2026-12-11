import CoreGraphics
import Foundation
import Testing

@testable import CocktailPlates

/// With `PLATE_PROOF_DIR` set, writes proof sheets of clear-ground plates in each style: every glass,
/// liquids from clear to opaque, and drinks overlapping each other, on the app's black and on
/// stripes (which show what the glass and liquid let through).
@Test func clearGroundProofSheets() throws {
  guard let dir = ProcessInfo.processInfo.environment["PLATE_PROOF_DIR"] else { return }
  let cache = PlateCache(directory: nil)
  let framing = PlateFraming(aspect: 0.6, padding: 0.08)
  func plate(_ spec: PlateSpec, _ style: PlateArtStyle) -> CGImage? {
    cache.imageNow(
      PlateRequest(
        spec: spec, style: style, layout: .glass(framing),
        ground: PlateGround.black.untextured.clear,
        pixelWidth: 384))
  }
  let amber = PlateColor("#c9832e"), red = PlateColor("#b3262e"), lime = PlateColor("#d9e3b0")
  let glasses = PlateGlass.allCases.map { glass in
    PlateSpec(
      name: "Glass \(glass.rawValue)", glass: glass, color: amber, opacity: 0.2,
      ice: glass == .highball || glass == .heavy || glass == .fluted ? .cubes : .none)
  }
  let opacities = [0.0, 0.3, 0.6, 0.85, 1].map { o in
    PlateSpec(
      name: "Opacity \(o)", glass: .highball, color: o < 0.9 ? red : PlateColor("#efe3c8"),
      opacity: o, ice: .cubes)
  }
  // Back to front within each group.
  let overlaps: [[PlateSpec]] = [
    [
      PlateSpec(name: "Daiquiri", glass: .coupe, color: lime, opacity: 0.5),
      PlateSpec(name: "Negroni", glass: .heavy, color: red, opacity: 0.3, ice: .block),
      PlateSpec(
        name: "Gin Tonic", glass: .highball, color: PlateColor("#e8efe9"), opacity: 0,
        ice: .cubes, sparkling: true),
    ],
    [
      PlateSpec(name: "Cream", glass: .heavy, color: PlateColor("#efe3c8"), opacity: 1),
      PlateSpec(name: "Martini", glass: .martini, color: PlateColor("#e6ead8"), opacity: 0),
      PlateSpec(name: "Flute", glass: .flute, color: PlateColor("#f1d98a"), opacity: 0.1),
    ],
  ]
  let pw = 180.0, ph = pw / framing.aspect, margin = 30.0
  let width = margin * 2 + pw + 8 * 150
  let height = margin * 4 + ph * 3
  let space = CGColorSpace(name: CGColorSpace.sRGB)!
  for style in PlateArtStyle.allCases {
    for background in ["black", "stripes"] {
      let ctx = try #require(
        CGContext(
          data: nil, width: Int(width), height: Int(height), bitsPerComponent: 8, bytesPerRow: 0,
          space: space,
          bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
            | CGBitmapInfo.byteOrder32Little.rawValue))
      ctx.setFillColor(CGColor(srgbRed: 0.07, green: 0.07, blue: 0.07, alpha: 1))
      ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
      if background == "stripes" {
        ctx.setFillColor(CGColor(srgbRed: 0.94, green: 0.9, blue: 0.85, alpha: 1))
        var x = -height
        while x < width {
          let p = CGMutablePath()
          p.addLines(between: [
            CGPoint(x: x, y: 0), CGPoint(x: x + 24, y: 0), CGPoint(x: x + 24 + height, y: height),
            CGPoint(x: x + height, y: height),
          ])
          ctx.addPath(p)
          ctx.fillPath()
          x += 48
        }
      }
      // Rows from the top (CG's y is up).
      func draw(_ spec: PlateSpec, x: Double, row: Int) {
        guard let image = plate(spec, style) else { return }
        let y = height - margin - Double(row + 1) * ph - Double(row) * margin
        ctx.draw(image, in: CGRect(x: x, y: y, width: pw, height: ph))
      }
      for (i, spec) in glasses.enumerated() { draw(spec, x: margin + Double(i) * 150, row: 0) }
      for (i, spec) in opacities.enumerated() { draw(spec, x: margin + Double(i) * 120, row: 1) }
      var x = margin
      for group in overlaps {
        for (i, spec) in group.enumerated() { draw(spec, x: x + Double(i) * 95, row: 2) }
        x += 95 * Double(group.count) + 260
      }
      let image = try #require(ctx.makeImage())
      let tag = ProcessInfo.processInfo.environment["PLATE_PROOF_TAG"] ?? "proof"
      try writePNG(
        image,
        to: URL(fileURLWithPath: dir).appendingPathComponent(
          "\(tag)-\(style.rawValue)-\(background).png"))
    }
  }
}
