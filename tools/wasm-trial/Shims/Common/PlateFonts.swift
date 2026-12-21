// Text widths without CoreText, for the engraved card's fit-to-rule. Kerning is left out, so a
// title that has to shrink may differ from the native card's size by a hair.
enum PlateFonts {
  private static let serif: [UInt32: Double] = {
    var out: [UInt32: Double] = [:]
    for pair in serifWidths.split(separator: " ") {
      let p = pair.split(separator: ":")
      out[UInt32(p[0])!] = Double(Int(p[1])!) / 1000
    }
    return out
  }()

  static func width(_ text: String, face: TextFace, size: Double, spacing: Double) -> Double {
    var w = 0.0
    for c in text.unicodeScalars {
      switch face {
      case .mono: w += 0.6 * size
      case .serifItalic, .condensed: w += (serif[c.value] ?? 0.45) * size
      }
      w += spacing
    }
    return w
  }
}
