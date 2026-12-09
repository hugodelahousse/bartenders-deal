import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO
import SwiftUI

/// The drink kit (#46): oil-painted layers generated once with Codex (tools/drink-kit), composed
/// per recipe. Each glass + ice combination is one painting whose drink was painted in a green key
/// color; the kit stores it with the drink turned gray plus a mask of where the drink is, and
/// recoloring is a gradient map through that mask. Garnishes are separate painted sprites placed
/// on the glass's anchors and hue-shifted for lemon, lime or orange. Any recipe, custom ones
/// included, gets a drink from its data.
enum DrinkKit {
  /// One base painting: where its glass sits, in unit coordinates of the image (0...1, top-left).
  struct Base: Decodable, Sendable {
    /// Left and right ends of the rim, and its height.
    var rim: [CGFloat]
    /// The drink's surface (or the top of the ice heap).
    var surface: CGFloat
    /// The bottom of the glass's foot.
    var foot: CGFloat
    /// The drink can't be recolored (a fixed-color painting, like Irish coffee).
    var fixed: Bool?

    var rimLeft: CGFloat { rim[0] }
    var rimRight: CGFloat { rim[1] }
    var rimY: CGFloat { rim[2] }
    var rimWidth: CGFloat { rim[1] - rim[0] }
    var centerX: CGFloat { (rim[0] + rim[1]) / 2 }
  }

  struct Manifest: Decodable, Sendable {
    /// Pixel size of every base painting.
    var size: [CGFloat]
    var bases: [String: Base]
  }

  nonisolated static let manifest: Manifest = {
    guard let url = Bundle.module.url(forResource: "kit", withExtension: "json"),
      let data = try? Data(contentsOf: url),
      let manifest = try? JSONDecoder().decode(Manifest.self, from: data)
    else { return Manifest(size: [768, 1152], bases: [:]) }
    return manifest
  }()

  // MARK: Choosing a base

  /// The painting for a drink: its glass with the closest ice the kit has.
  static func baseName(_ drink: PaintedDrink) -> String {
    let glass = "\(drink.vessel)"
    let ice: [String] =
      switch drink.base.ice {
      case .none: ["none", "cubes"]
      case .bigCube: ["bigCube", "cubes", "none"]
      case .cubes: ["cubes", "bigCube", "cracked", "crushed", "none"]
      case .cracked: ["cracked", "cubes", "crushed", "none"]
      case .crushed: ["crushed", "cracked", "cubes", "none"]
      }
    var names = ice.map { "\(glass)-\($0)" }
    if drink.base.foam != nil { names.insert("\(glass)-foam", at: 0) }
    let bases = manifest.bases
    if let name = names.first(where: { bases[$0] != nil }) { return name }
    // A glass the kit doesn't paint yet: the nearest shape that it does.
    let fallback: [String: String] = [
      "doubleRocks": "oldFashioned", "copo": "goblet", "hurricane": "highball",
      "tiki": "highball", "julepCup": "oldFashioned", "copperMug": "oldFashioned",
      "clayCup": "oldFashioned", "irishCoffee": "goblet", "wine": "goblet", "goblet": "coupe",
      "martini": "coupe", "flute": "highball",
    ]
    if let other = fallback[glass], other != glass {
      var d = drink
      d.vessel = PaintedGlass.allCases.first { "\($0)" == other } ?? .coupe
      return baseName(d)
    }
    return bases.keys.sorted().first ?? "coupe-none"
  }

  // MARK: Rendering

  /// The drink at `size` points × `scale`, framed for a hero (the whole painting, filling the
  /// frame) or a card (cropped around the glass).
  @MainActor
  static func render(
    _ drink: PaintedDrink, size: CGSize, scale: CGFloat, framing: DrinkStage.Framing
  ) -> CGImage? {
    let name = baseName(drink)
    guard let base = manifest.bases[name], let painting = composed(drink, base: name, info: base)
    else { return nil }
    let pw = CGFloat(painting.width)
    let ph = CGFloat(painting.height)
    let px = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
    guard px.width >= 1, px.height >= 1 else { return nil }

    // The part of the painting to show, in its pixels.
    let aspect = px.width / px.height
    var crop: CGRect
    switch framing {
    case .hero:
      // Fill the frame with the painting, centered on the glass.
      if aspect < pw / ph {
        crop = CGRect(x: base.centerX * pw - ph * aspect / 2, y: 0, width: ph * aspect, height: ph)
      } else {
        let h = pw / aspect
        let mid = (base.rimY + base.foot) / 2 * ph
        crop = CGRect(x: 0, y: mid - h / 2, width: pw, height: h)
      }
    case .card:
      // The glass and a little of the bar around it, grown to the frame's aspect.
      let top = min(base.rimY, base.surface) - base.rimWidth * 0.45
      let bottom = base.foot + base.rimWidth * 0.12
      let h = (bottom - top) * ph
      crop = CGRect(x: base.centerX * pw - h / 2, y: top * ph, width: h, height: h)
      if aspect > 1 {
        let w = h * aspect
        crop = CGRect(x: crop.midX - w / 2, y: crop.minY, width: w, height: h)
      } else {
        let hh = h / aspect
        crop = CGRect(x: crop.minX, y: crop.maxY - hh * 0.85 - h * 0.15, width: h, height: hh)
      }
      if crop.width > pw || crop.height > ph {
        let k = min(pw / crop.width, ph / crop.height)
        crop = CGRect(
          x: crop.midX - crop.width * k / 2, y: crop.midY - crop.height * k / 2,
          width: crop.width * k, height: crop.height * k)
      }
    }
    crop.origin.x = min(max(0, crop.minX), max(0, pw - crop.width))
    crop.origin.y = min(max(0, crop.minY), max(0, ph - crop.height))

    guard
      let ctx = CGContext(
        data: nil, width: Int(px.width), height: Int(px.height), bitsPerComponent: 8,
        bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { return nil }
    ctx.interpolationQuality = .high
    ctx.setFillColor(CGColor(gray: 0, alpha: 1))
    ctx.fill(CGRect(origin: .zero, size: px))
    // Painting pixels (top-left origin) → context (bottom-left origin).
    let k = px.width / crop.width
    ctx.translateBy(x: 0, y: px.height)
    ctx.scaleBy(x: k, y: -k)
    ctx.translateBy(x: -crop.minX, y: -crop.minY)
    // CGContext.draw puts the image upright in a flipped space only if we flip it back locally.
    func draw(_ image: CGImage, in rect: CGRect, rotation: CGFloat = 0) {
      ctx.saveGState()
      ctx.translateBy(x: rect.midX, y: rect.midY)
      ctx.rotate(by: rotation)
      ctx.scaleBy(x: 1, y: -1)
      ctx.draw(
        image,
        in: CGRect(x: -rect.width / 2, y: -rect.height / 2, width: rect.width, height: rect.height))
      ctx.restoreGState()
    }
    draw(painting, in: CGRect(x: 0, y: 0, width: pw, height: ph))
    for (i, garnish) in drink.base.garnishes.prefix(2).enumerated() {
      placeGarnish(garnish, slot: i, base: base, pw: pw, ph: ph, draw: draw)
    }
    // Whatever part of a garnish is inside the glass is seen through it and the drink: paint
    // the glass and drink back over it, through the drink's mask.
    if base.fixed != true, let inside = inside(painting, base: name) {
      ctx.saveGState()
      ctx.setAlpha(0.65)
      draw(inside, in: CGRect(x: 0, y: 0, width: pw, height: ph))
      ctx.restoreGState()
    }
    return ctx.makeImage()
  }

  // MARK: Recoloring

  private static let ciContext = CIContext(options: [.cacheIntermediates: false])

  /// The base painting with its drink recolored (memoized per base + color).
  @MainActor
  static func composed(_ drink: PaintedDrink, base name: String, info: Base) -> CGImage? {
    guard let gray = image("kit-\(name)", ext: "jpg") else { return nil }
    if info.fixed == true { return gray }
    guard let mask = image("kit-\(name)-liquid", ext: "png") else { return gray }
    let key = "\(name)|\(drink.base.liquid)|\(String(describing: drink.secondTone))"
    if let hit = composedCache[key] { return hit }
    let input = CIImage(cgImage: gray)
    func mapped(_ color: RGBA) -> CIImage? {
      let map = CIFilter.colorMap()
      map.inputImage = input
      map.gradientImage = ramp(color)
      return map.outputImage
    }
    var drinkImage = mapped(drink.base.liquid)
    if let tone = drink.secondTone {
      // A floated layer near the surface, or a sunk one pooling at the bottom: the second
      // color fades in over the body along the glass's height (CI's y runs up).
      let ph = input.extent.height
      let top = info.surface
      let bottom = info.foot - (info.foot - top) * 0.15
      let (color, from, to): (RGBA, CGFloat, CGFloat) =
        switch tone {
        case .top(let c): (c, top + (bottom - top) * 0.22, top + (bottom - top) * 0.05)
        case .bottom(let c): (c, top + (bottom - top) * 0.35, bottom - (bottom - top) * 0.2)
        }
      let fade = CIFilter.linearGradient()
      fade.point0 = CGPoint(x: 0, y: ph * (1 - from))
      fade.point1 = CGPoint(x: 0, y: ph * (1 - to))
      fade.color0 = CIColor(red: 0, green: 0, blue: 0)
      fade.color1 = CIColor(red: 1, green: 1, blue: 1)
      let mix = CIFilter.blendWithMask()
      mix.inputImage = mapped(color)
      mix.backgroundImage = drinkImage
      mix.maskImage = fade.outputImage?.cropped(to: input.extent)
      drinkImage = mix.outputImage
    }
    let blend = CIFilter.blendWithMask()
    blend.inputImage = drinkImage
    blend.backgroundImage = input
    blend.maskImage = CIImage(cgImage: mask)
    guard let out = blend.outputImage,
      let cg = ciContext.createCGImage(out, from: input.extent)
    else { return gray }
    if composedCache.count > 48 { composedCache.removeAll() }
    composedCache[key] = cg
    return cg
  }

  /// The painting cut out by the drink's mask: what's seen through the glass.
  static func inside(_ painting: CGImage, base name: String) -> CGImage? {
    guard let mask = image("kit-\(name)-liquid", ext: "png") else { return nil }
    let src = CIImage(cgImage: painting)
    let cut = CIFilter.blendWithMask()
    cut.inputImage = src
    cut.backgroundImage = CIImage.empty()
    cut.maskImage = CIImage(cgImage: mask)
    guard let out = cut.outputImage else { return nil }
    return ciContext.createCGImage(out, from: src.extent)
  }

  @MainActor private static var composedCache: [String: CGImage] = [:]

  /// Gray → drink: shadows a deep, saturated version of the color, mids the color itself,
  /// highlights warmed by the lamp and then near white.
  static func ramp(_ color: RGBA) -> CIImage {
    let c = color.opacity(1).saturated(1.2)
    let stops: [(Double, RGBA)] = [
      (0, c.scaled(0.16).mixed(Ink.void, 0.3)), (0.3, c.scaled(0.5).saturated(1.2)),
      (0.6, c), (0.85, c.mixed(Ink.tungsten, 0.3).scaled(1.12)),
      (1, c.mixed(Ink.ivory, 0.65)),
    ]
    var bytes = [UInt8](repeating: 255, count: 256 * 4)
    for i in 0..<256 {
      let x = Double(i) / 255
      let j = max(0, (stops.firstIndex { $0.0 >= x } ?? stops.count - 1) - 1)
      let (x0, c0) = stops[j]
      let (x1, c1) = stops[min(j + 1, stops.count - 1)]
      let c = c0.mixed(c1, x1 > x0 ? (x - x0) / (x1 - x0) : 0)
      bytes[i * 4] = UInt8(max(0, min(255, c.red * 255)))
      bytes[i * 4 + 1] = UInt8(max(0, min(255, c.green * 255)))
      bytes[i * 4 + 2] = UInt8(max(0, min(255, c.blue * 255)))
    }
    return CIImage(
      bitmapData: Data(bytes), bytesPerRow: 256 * 4, size: CGSize(width: 256, height: 1),
      format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
  }

  // MARK: Garnishes

  /// Each sprite's painted hue (degrees), so a garnish can be shifted to the recipe's fruit.
  static let spriteHue: [String: Double] = ["g-wheel": 30, "g-twist": 30, "g-wedge": 75]

  static func placeGarnish(
    _ g: ProceduralDrink.Garnish, slot: Int, base b: Base, pw: CGFloat, ph: CGFloat,
    draw: (CGImage, CGRect, CGFloat) -> Void
  ) {
    let rimW = b.rimWidth * pw
    let right = CGPoint(x: (b.rimRight - b.rimWidth * 0.06) * pw, y: b.rimY * ph)
    let left = CGPoint(x: (b.rimLeft + b.rimWidth * 0.12) * pw, y: b.rimY * ph)
    let center = CGPoint(x: b.centerX * pw, y: b.surface * ph)
    let onRim = slot == 0 ? right : left
    func put(
      _ name: String, at p: CGPoint, size: CGFloat, anchor: CGPoint, tint: RGBA? = nil,
      rotation: CGFloat = 0, squash: CGFloat = 1
    ) {
      guard var sprite = image("kit-\(name)", ext: "png") else { return }
      if let tint, let from = spriteHue[name], let shifted = shiftHue(sprite, from: from, to: tint)
      {
        sprite = shifted
      }
      if let lit = relight(sprite) { sprite = lit }
      let aspect = CGFloat(sprite.width) / CGFloat(sprite.height)
      let w = (aspect >= 1 ? size : size * aspect) * squash
      let h = aspect >= 1 ? size / aspect : size
      draw(
        sprite, CGRect(x: p.x - w * anchor.x, y: p.y - h * anchor.y, width: w, height: h), rotation)
    }
    switch g {
    case .wheel(let c):
      put(
        "g-wheel",
        at: CGPoint(x: (b.rimLeft + b.rimWidth * 0.3) * pw, y: b.rimY * ph + rimW * 0.2),
        size: rimW * 0.46, anchor: CGPoint(x: 0.5, y: 0.5), tint: c, rotation: -0.1,
        squash: 0.5)
    case .wedge(let c):
      put(
        "g-wedge", at: onRim, size: rimW * 0.38, anchor: CGPoint(x: 0.5, y: 0.45), tint: c,
        rotation: -0.2)
    case .twist(let c):
      put(
        "g-twist", at: CGPoint(x: left.x + rimW * 0.08, y: left.y), size: rimW * 0.55,
        anchor: CGPoint(x: 0.45, y: 0.35), tint: c,
        rotation: -0.25)
    case .cherry:
      put(
        "g-cherry", at: CGPoint(x: center.x + rimW * 0.15, y: b.rimY * ph + rimW * 0.1),
        size: rimW * 0.28, anchor: CGPoint(x: 0.5, y: 0.7))
    case .olive:
      put(
        "g-olives", at: CGPoint(x: b.centerX * pw + rimW * 0.12, y: b.rimY * ph), size: rimW * 0.7,
        anchor: CGPoint(x: 0.5, y: 0.45), rotation: 0.35)
    case .mint:
      put(
        "g-mint", at: CGPoint(x: center.x - rimW * 0.08, y: min(b.surface, b.rimY) * ph),
        size: rimW * 0.55, anchor: CGPoint(x: 0.5, y: 0.8))
    case .berries, .grapes:
      put(
        "g-berries", at: CGPoint(x: center.x + rimW * 0.1, y: min(b.surface, b.rimY) * ph),
        size: rimW * 0.36, anchor: CGPoint(x: 0.5, y: 0.7))
    case .coffeeBeans:
      put(
        "g-beans", at: CGPoint(x: center.x, y: b.surface * ph + rimW * 0.02), size: rimW * 0.26,
        anchor: CGPoint(x: 0.5, y: 0.5))
    case .pineapple:
      put(
        "g-pineapple", at: onRim, size: rimW * 0.5, anchor: CGPoint(x: 0.5, y: 0.5), rotation: 0.2)
    case .celery:
      put(
        "g-celery", at: CGPoint(x: left.x + rimW * 0.05, y: b.rimY * ph), size: rimW * 1.0,
        anchor: CGPoint(x: 0.5, y: 0.45), rotation: -0.12)
    case .passionFruit:
      put(
        "g-passion", at: CGPoint(x: center.x, y: min(b.surface, b.rimY) * ph), size: rimW * 0.4,
        anchor: CGPoint(x: 0.5, y: 0.65))
    case .nutmeg, .chili: break
    }
  }

  /// Puts a sprite under the scene's light: the sprites are painted evenly lit on a flat
  /// background, the drinks under one dim tungsten lamp from the upper left. So: darker overall,
  /// warm on the lamp side, falling to shadow at the lower right.
  static func relight(_ image: CGImage) -> CGImage? {
    let src = CIImage(cgImage: image)
    let e = src.extent
    let exposure = CIFilter.exposureAdjust()
    exposure.inputImage = src
    exposure.ev = -0.35
    let color = CIFilter.colorControls()
    color.inputImage = exposure.outputImage
    color.saturation = 0.85
    color.contrast = 1.08
    let light = CIFilter.linearGradient()
    light.point0 = CGPoint(x: e.minX + e.width * 0.15, y: e.maxY - e.height * 0.1)
    light.point1 = CGPoint(x: e.maxX, y: e.minY)
    light.color0 = CIColor(red: 1.2, green: 1.05, blue: 0.85)
    light.color1 = CIColor(red: 0.5, green: 0.42, blue: 0.4)
    let multiply = CIFilter.multiplyCompositing()
    multiply.inputImage = light.outputImage?.cropped(to: e)
    multiply.backgroundImage = color.outputImage
    let keep = CIFilter.blendWithAlphaMask()
    keep.inputImage = multiply.outputImage
    keep.backgroundImage = CIImage.empty()
    keep.maskImage = src
    guard let out = keep.outputImage else { return nil }
    return ciContext.createCGImage(out, from: e)
  }

  /// A sprite with its hue turned from `from` (degrees) to the color's hue.
  static func shiftHue(_ image: CGImage, from: Double, to color: RGBA) -> CGImage? {
    let r = color.red, g = color.green, b = color.blue
    let mx = max(r, g, b), mn = min(r, g, b)
    guard mx - mn > 0.05 else { return nil }
    var hue: Double
    if mx == r {
      hue = (g - b) / (mx - mn)
    } else if mx == g {
      hue = 2 + (b - r) / (mx - mn)
    } else {
      hue = 4 + (r - g) / (mx - mn)
    }
    hue = (hue * 60 + 360).truncatingRemainder(dividingBy: 360)
    let delta = hue - from
    guard abs(delta) > 4 else { return nil }
    let f = CIFilter.hueAdjust()
    f.inputImage = CIImage(cgImage: image)
    f.angle = Float(delta * .pi / 180)
    guard let out = f.outputImage else { return nil }
    return ciContext.createCGImage(out, from: out.extent)
  }

  // MARK: Images

  nonisolated(unsafe) private static var images: [String: CGImage] = [:]
  private static let lock = NSLock()

  static func image(_ name: String, ext: String) -> CGImage? {
    lock.lock()
    defer { lock.unlock() }
    if let hit = images[name] { return hit }
    guard let url = Bundle.module.url(forResource: name, withExtension: ext),
      let src = CGImageSourceCreateWithURL(url as CFURL, nil),
      let img = CGImageSourceCreateImageAtIndex(
        src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    else { return nil }
    images[name] = img
    return img
  }
}
