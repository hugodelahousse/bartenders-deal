import CoreGraphics
import CoreText
import Foundation

/// The three plate typefaces, loaded from the package's woff2 files without registering them
/// app-wide. Each face uses its latin file, falling back to latin-ext for other glyphs.
enum PlateFonts {
  private struct Descriptor: @unchecked Sendable {
    let value: CTFontDescriptor
  }

  private static func load(_ file: String, weight: Double?) -> Descriptor? {
    func descriptor(_ subset: String) -> CTFontDescriptor? {
      guard
        let url = Bundle.module.url(
          forResource: "\(file)-\(subset)", withExtension: "woff2", subdirectory: "Fonts"),
        let data = try? Data(contentsOf: url),
        let list = CTFontManagerCreateFontDescriptorsFromData(data as CFData) as? [CTFontDescriptor]
      else { return nil }
      return list.first
    }
    guard let latin = descriptor("latin") else { return nil }
    var attrs: [CFString: Any] = [:]
    if let ext = descriptor("latin-ext") { attrs[kCTFontCascadeListAttribute] = [ext] }
    // The files are variable fonts; pin the weight axis like CSS `font-weight` does.
    if let weight { attrs[kCTFontVariationAttribute] = [0x7767_6874 as UInt32: weight] }  // 'wght'
    return Descriptor(value: CTFontDescriptorCreateCopyWithAttributes(latin, attrs as CFDictionary))
  }

  private static let mono = load("IBMPlexMono-400", weight: 400)
  private static let serif = load("CormorantGaramond-500italic", weight: 500)
  private static let condensed = load("BigShouldersDisplay-800", weight: 800)

  static func line(_ s: String, face: TextFace, size: Double, spacing: Double) -> CTLine {
    var attrs: [CFString: Any] = [
      kCTFontAttributeName: font(face, size: size),
      kCTForegroundColorFromContextAttributeName: true,
    ]
    if spacing != 0 { attrs[kCTKernAttributeName] = spacing }
    return CTLineCreateWithAttributedString(
      CFAttributedStringCreate(nil, s as CFString, attrs as CFDictionary))
  }

  static func width(_ text: String, face: TextFace, size: Double, spacing: Double) -> Double {
    CTLineGetTypographicBounds(line(text, face: face, size: size, spacing: spacing), nil, nil, nil)
  }

  static func font(_ face: TextFace, size: Double) -> CTFont {
    let d: Descriptor? =
      switch face {
      case .mono: mono
      case .serifItalic: serif
      case .condensed: condensed
      }
    if let d { return CTFontCreateWithFontDescriptor(d.value, size, nil) }
    return CTFontCreateUIFontForLanguage(.system, size, nil)!
  }
}

/// The plates' typefaces, for an interface that sets its type to match them.
public enum PlateTypeface: Sendable, CaseIterable {
  /// Big Shoulders Display 800: the riso titles.
  case condensed
  /// IBM Plex Mono 400: the card numbers and footers.
  case mono
  /// Cormorant Garamond 500 italic: the engraved titles.
  case serifItalic

  public func font(size: Double) -> CTFont {
    switch self {
    case .condensed: PlateFonts.font(.condensed, size: size)
    case .mono: PlateFonts.font(.mono, size: size)
    case .serifItalic: PlateFonts.font(.serifItalic, size: size)
    }
  }
}

/// The riso plates' grain, for interface surfaces that print like them.
public enum PlateTexture {
  /// A square of riso grain, `pixels` wide: white where ink lands, black in the gaps. `scale` is
  /// pixels per point, so the speckle is the plates' size on screen.
  public static func grain(pixels: Int, scale: Double) -> CGImage {
    let side = Double(pixels) / scale / 2.4  // user units: plates are ~2.4 pt per unit at card size
    return PlateFilter.grain.mask(
      box: CGRect(x: 0, y: 0, width: side, height: side), width: pixels, height: pixels)
  }

  /// A square of the riso paper tooth as it prints on a dark ground: warm specks, transparent
  /// between them. Laid over a dark page it matches plates drawn on `.black` (with
  /// `texture: false`, so it isn't doubled), and since it's plain alpha it needs no blend mode.
  /// `pointsPerUnit` sets the tooth's size: ~0.9 matches a Library card's plate.
  ///
  /// The pixels are written straight from the noise, not composited with Core Graphics
  /// (`clip(to:mask:)` + `fill`): on a cold first launch, while the plates render, that drew
  /// some rows of the tile with the wrong density, and the window's paper showed it as bands
  /// every tile (#164).
  public static func paper(
    pixels: Int, scale: Double, pointsPerUnit: Double = 0.9, opacity: Double = 0.2
  ) -> CGImage {
    let side = Double(pixels) / scale / pointsPerUnit
    let mask = PlateFilter.paper.maskBytes(
      box: CGRect(x: 0, y: 0, width: side, height: side), width: pixels, height: pixels)
    let (r, g, b) = PlateFilter.paperSpeckle
    // Premultiplied RGBA: the speckle colour at the mask's coverage times `opacity`.
    var rgba = [UInt8](repeating: 0, count: pixels * pixels * 4)
    for (i, m) in mask.enumerated() where m > 0 {
      let a = Double(m) / 255 * opacity
      rgba[i * 4] = UInt8((r * a * 255).rounded())
      rgba[i * 4 + 1] = UInt8((g * a * 255).rounded())
      rgba[i * 4 + 2] = UInt8((b * a * 255).rounded())
      rgba[i * 4 + 3] = UInt8((a * 255).rounded())
    }
    return CGImage(
      width: pixels, height: pixels, bitsPerComponent: 8, bitsPerPixel: 32,
      bytesPerRow: pixels * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
      provider: CGDataProvider(data: Data(rgba) as CFData)!, decode: nil,
      shouldInterpolate: false, intent: .defaultIntent)!
  }
}
