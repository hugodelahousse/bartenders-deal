import SwiftUI

/// The painted layers of a drink, back to front, painted in one pass into one bitmap
/// (`PaintedDrinkRenderer`). Layers seen through the glass are clipped to it.
enum DrinkLayer: Int, CaseIterable, Identifiable {
  case backdrop, floor, backGlass, liquid, garnishIn, ice, frontGlass, garnishTop

  var id: Int { rawValue }

  enum Mask { case none, glass, glassAndAbove }

  /// Layers seen through the glass are masked to its silhouette (ice may heap above the rim).
  var mask: Mask {
    switch self {
    case .backGlass, .liquid: .glass
    case .ice: .glassAndAbove
    default: .none
    }
  }

  @MainActor func paint(_ painter: Painter, _ s: DrinkStage) {
    var rng = PaintRNG(seed: s.seed, salt: UInt64(rawValue + 1))
    switch self {
    case .backdrop: Self.backdrop(painter, s, &rng)
    case .floor: Self.floor(painter, s, &rng)
    case .backGlass: GlassPainting.back(painter, s, &rng)
    case .liquid: LiquidPainting.paint(painter, s, &rng)
    case .garnishIn: GarnishPainting.paint(painter, s, inDrink: true, &rng)
    case .ice: IcePainting.paint(painter, s, &rng)
    case .frontGlass: GlassPainting.front(painter, s, &rng)
    case .garnishTop: GarnishPainting.paint(painter, s, inDrink: false, &rng)
    }
  }

  // MARK: Backdrop: the void, a warm haze behind the lamp side.

  static func backdrop(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let rect = CGRect(origin: .zero, size: s.size)
    p.context.fill(Path(rect), with: .color(.black))
    let reach = max(s.w, s.h * 0.7)
    let haze = CGPoint(x: s.cx - reach * 0.55, y: s.top + s.h * 0.2)
    p.context.fill(
      Path(rect),
      with: .radialGradient(
        Gradient(colors: [Ink.umber.opacity(0.5).color, Ink.umber.opacity(0.15).color, .clear]),
        center: haze, startRadius: 0, endRadius: reach * 1.4))
    // A few broad, quiet strokes so the void reads as painted, not empty.
    p.fill(
      Path(
        ellipseIn: CGRect(
          x: haze.x - reach * 1.1, y: haze.y - reach * 0.75, width: reach * 2.2,
          height: reach * 1.5)),
      spacing: reach * 0.13, length: reach * 0.75, width: reach * 0.17, angle: -0.5,
      angleJitter: 0.15, stamps: BrushStamps.dry, clip: false, rng: &rng
    ) { pt, rng in
      let d = hypot(pt.x - haze.x, (pt.y - haze.y) * 1.4) / (reach * 1.1)
      guard d < 1 else { return nil }
      let tone = rng.unit() < 0.3 ? Ink.teal.scaled(0.5) : Ink.umber.mixed(Ink.ember, 0.1)
      return (tone, 0.14 * (1 - d))
    }
    // Teal shadow air on the far side.
    p.context.fill(
      Path(rect),
      with: .radialGradient(
        Gradient(colors: [Ink.teal.opacity(0.14).color, .clear]),
        center: CGPoint(x: s.cx + reach * 0.8, y: s.top + s.h * 0.5), startRadius: 0,
        endRadius: reach))
  }

  // MARK: Floor: a calm lit pool under the glass, the drink's light thrown right, then black.

  static func floor(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let baseY = s.baseY
    let r = max(s.w, s.h * 0.55)
    let center = CGPoint(x: s.cx - r * 0.12, y: baseY + r * 0.03)
    // One soft wash first, so the strokes on top can stay few and quiet.
    var wash = p.context
    wash.scaleBy(x: 1, y: 0.22)
    wash.fill(
      Path(
        CGRect(
          x: center.x - r * 1.4, y: (center.y - r * 1.4 * 0.22) / 0.22, width: r * 2.8,
          height: r * 2.8)),
      with: .radialGradient(
        Gradient(colors: [
          Ink.umber.mixed(Ink.ember, 0.35).opacity(0.75).color, Ink.umber.opacity(0.35).color,
          .clear,
        ]), center: CGPoint(x: center.x, y: center.y / 0.22), startRadius: 0, endRadius: r * 1.25))
    // Long, level strokes: the grain of the bar top, catching the lamp near the glass.
    p.fill(
      Path(
        ellipseIn: CGRect(
          x: center.x - r * 1.2, y: center.y - r * 0.2, width: r * 2.4, height: r * 0.4)),
      spacing: r * 0.05, length: r * 0.8, width: r * 0.05, angle: 0, angleJitter: 0.015,
      stamps: [2, 5], clip: false, rng: &rng
    ) { pt, rng in
      let d = hypot((pt.x - center.x) / (r * 1.2), (pt.y - center.y) / (r * 0.2))
      guard d < 0.95, rng.unit() < 0.7 else { return nil }
      let light = (1 - d) * (pt.x < s.cx ? 1 : 0.75)
      let color =
        light > 0.5
        ? Ink.ember.mixed(Ink.tungsten, 0.3).scaled(0.7) : Ink.umber.mixed(Ink.ember, 0.2)
      return (color, 0.35 * pow(light, 1.2))
    }
    // Light through the drink, thrown onto the bar to the right of the glass.
    if !s.vessel.isOpaque {
      let tones = LiquidPainting.tones(s)
      let caustic = CGPoint(x: s.cx + r * 0.5, y: baseY + r * 0.05)
      var glow = p.context
      glow.scaleBy(x: 1, y: 0.2)
      glow.fill(
        Path(
          ellipseIn: CGRect(
            x: caustic.x - r * 0.55, y: (caustic.y - r * 0.11) / 0.2, width: r * 1.1,
            height: r * 1.1)),
        with: .radialGradient(
          Gradient(colors: [tones.glow.opacity(0.45 * s.base.liquid.alpha).color, .clear]),
          center: CGPoint(x: caustic.x, y: caustic.y / 0.2), startRadius: 0, endRadius: r * 0.55))
    }
    // Contact shadow: the glass sits on the wood.
    let contact = s.arc(1, inset: s.half(1) * 0.05, from: 0, to: .pi, steps: 16)
    p.strokeAlong(
      contact, width: { _ in max(2, s.half(1) * (s.vessel.isStemmed ? 0.05 : 0.1)) },
      color: { _ in Ink.void }, opacity: { _ in s.vessel.isStemmed ? 0.5 : 0.8 },
      stamps: BrushStamps.opaque, rng: &rng)
  }
}

/// The kit's paints: Low Light anchors from docs/illustration-style.md.
enum Ink {
  static let ember = Palette.ember
  static let tungsten = Palette.tungsten
  static let ivory = RGBA(hex: 0xEADBC8)
  static let teal = RGBA(hex: 0x2F4A4E)
  static let blueGray = RGBA(hex: 0x4A5560)
  static let violet = RGBA(hex: 0x3D3346)
  static let umber = RGBA(hex: 0x4A2E1E)
  static let void = RGBA(hex: 0x0A0806)
}
