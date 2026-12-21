import Foundation

/// The riso title's ink. On a dark ground it's the drink's own colour, so a Cosmopolitan's title is
/// pink rather than vodka's charcoal; the glass and small text keep the `key` ink. On paper it's
/// always `key`: yellow drinks would have to darken to olive to read there.
func risoTitleInk(_ m: DrinkModel, key: PlateColor, liquid: PlateColor, dark: Bool) -> PlateColor {
  guard dark, m.isNative else { return key }
  // Espresso is too dark to lift without turning coral. Its crema already reads.
  if m.spec.appearance?.crema == true, let crema = m.spec.foamColor {
    return readableOnDark(crema)
  }
  var ink = liquid
  if m.gradient != nil || m.layer != nil {
    // The most colourful band of a layered or graded drink.
    let bands = (1...9).map {
      m.colorAt(lerp(m.glass.floorY, m.fillY, Double($0) / 10))
    }
    ink = (m.gradient == nil ? [liquid] + bands : bands).max { chroma($0) < chroma($1) } ?? liquid
  }
  // Nearly clear, like a gin and tonic: there's no colour to take. (`opacity` is cloudiness, not
  // strength: a clear Negroni is still red.)
  return chroma(ink) < 36 ? key : readableOnDark(ink)
}

/// The spread between a colour's strongest and weakest channel, 0 to 255.
private func chroma(_ c: PlateColor) -> Double {
  c.vector.max() - c.vector.min()
}

/// `color` with its hue kept, as a clean spot ink light enough to read on black.
private func readableOnDark(_ color: PlateColor) -> PlateColor {
  let v = color.vector / 255
  let hi = v.max(), lo = v.min(), d = hi - lo
  guard d > 0 else { return color }
  let start = (hi + lo) / 2
  let sector =
    hi == v.x ? (v.y - v.z) / d : hi == v.y ? 2 + (v.z - v.x) / d : 4 + (v.x - v.y) / d
  let hue = sector < 0 ? sector + 6 : sector
  let saturation = d / (1 - abs(2 * start - 1))
  // Lifting a dark brown at full strength turns it coral.
  let strength = start < 0.25 ? min(saturation, 0.38) : clamp(saturation * 1.1, 0.45, 0.8)
  func rgb(_ lightness: Double) -> SIMD3<Double> {
    let a = strength * min(lightness, 1 - lightness)
    func channel(_ n: Double) -> Double {
      let k = (n + hue * 2).truncatingRemainder(dividingBy: 12)
      return lightness - a * max(-1, min(k - 3, 9 - k, 1))
    }
    return .init(channel(0), channel(8), channel(4))
  }
  var lightness = start
  while luminance(rgb(lightness)) < 0.27, lightness < 0.95 { lightness += 0.005 }
  while luminance(rgb(lightness)) > 0.52, lightness > 0.05 { lightness -= 0.005 }
  return PlateColor(rounding: rgb(lightness) * 255)
}

/// WCAG relative luminance of an sRGB colour, channels 0 to 1.
func luminance(_ c: SIMD3<Double>) -> Double {
  func linear(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
  return 0.2126 * linear(c.x) + 0.7152 * linear(c.y) + 0.0722 * linear(c.z)
}
