// Draws the website's riso drinks (`scripts/site-assets`), standing on one line:
//
//   plate-art drinks <out.png> <pixel height> <gap> <drink>...
//       on a clear ground, for the site's black page. <gap> is the space between glasses as a
//       fraction of the height; negative overlaps them.
//   plate-art card <out.png> <headline> <drink>...
//       the landing page's 1200×630 link preview: the headline over the drinks, on black.
//   plate-art icon <out.png> <pixels> <layer.png>...
//       the app icon's layers (`App/AppIcon.icon/Assets`), back to front, flat on black: the
//       site's touch icon. The system rounds its corners.
//   plate-art favicon <out.png> <pixels> <drink>
//       a drink for a browser tab, on a black square with rounded corners: filling it, and lit
//       brighter, so it holds at 16 and 32 px.
//   plate-art cocktails <cocktails.json> <out folder>
//       every cocktail page's pictures (`scripts/site-cocktails`): `<slug>.png`, the drink on
//       black, and `<slug>-card.png`, its 1200×630 link preview with the name and measures.
//
// A <drink> is `<recipe id>[:<height>]`, its height (garnish included) as a fraction of the
// tallest, or `empty` for a coupe with nothing in it. A `|` breaks the headline.
import CocktailPlates
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import RecipeKit
import UniformTypeIdentifiers

func fail(_ message: String) -> Never {
  FileHandle.standardError.write(Data("plate-art: \(message)\n".utf8))
  exit(1)
}

let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
let recipes = BundledSeed.allCases.flatMap { (try? SeedCatalog.bundled($0).recipes) ?? [] }

func canvas(_ width: Int, _ height: Int, opaque: Bool) -> CGContext {
  let alpha: CGImageAlphaInfo = opaque ? .noneSkipLast : .premultipliedLast
  guard
    let context = CGContext(
      data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: srgb,
      bitmapInfo: alpha.rawValue)
  else { fail("no context") }
  context.interpolationQuality = .high
  return context
}

/// The image without its transparent margins.
func trimmed(_ image: CGImage) -> CGImage {
  let width = image.width, height = image.height
  let context = canvas(width, height, opaque: false)
  context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
  guard let data = context.data else { fail("no pixels") }
  let pixels = data.bindMemory(to: UInt8.self, capacity: context.bytesPerRow * height)
  var minX = width, maxX = -1, minY = height, maxY = -1
  for y in 0..<height {
    for x in 0..<width where pixels[y * context.bytesPerRow + x * 4 + 3] > 8 {
      minX = min(minX, x)
      maxX = max(maxX, x)
      minY = min(minY, y)
      maxY = max(maxY, y)
    }
  }
  guard maxX >= minX,
    let drink = context.makeImage()?.cropping(
      to: CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1))
  else { fail("an empty drawing") }
  return drink
}

struct Drink {
  let image: CGImage
  /// Fraction of the tallest drink's height.
  let height: Double

  init(_ argument: String, pixels: Double) {
    let parts = argument.split(separator: ":")
    let id = String(parts[0])
    height = parts.count > 1 ? Double(parts[1]) ?? 1 : 1
    let spec: PlateSpec
    if id == "empty" {
      // As good as empty: a trace of black, which the page's black hides.
      spec = PlateSpec(name: "", glass: .coupe, fill: 0.03, color: PlateColor(r: 0, g: 0, b: 0))
    } else if let recipe = recipes.first(where: { $0.id == id }) {
      spec = PlateSpec(recipe: recipe)
    } else {
      fail("no seed recipe \(id)")
    }
    // Drawn larger than it's used: the trim takes the margins off.
    let request = PlateRequest(
      spec: spec, style: .riso, layout: .glass(PlateFraming(aspect: 1, padding: 0.06)),
      ground: .black.clear, pixelWidth: Int(pixels * 1.5))
    guard let plate = PlateRenderer.image(request) else { fail("can't draw \(id)") }
    image = trimmed(plate)
  }

  func size(tallest: Double) -> CGSize {
    let h = tallest * height
    return CGSize(width: h * Double(image.width) / Double(image.height), height: h)
  }
}

/// Draws the drinks left to right from `x`, their feet on `y`.
func draw(
  _ drinks: [Drink], in context: CGContext, x: Double, y: Double, tallest: Double, gap: Double
) {
  var x = x
  for drink in drinks {
    let size = drink.size(tallest: tallest)
    context.draw(drink.image, in: CGRect(origin: CGPoint(x: x, y: y), size: size))
    x += size.width + gap * tallest
  }
}

func width(_ drinks: [Drink], tallest: Double, gap: Double) -> Double {
  drinks.map { $0.size(tallest: tallest).width }.reduce(0, +) + gap * tallest
    * Double(drinks.count - 1)
}

func write(_ context: CGContext, to path: String) {
  guard let image = context.makeImage() else { fail("can't write \(path)") }
  write(image, to: path)
}

func write(_ image: CGImage, to path: String) {
  guard
    let destination = CGImageDestinationCreateWithURL(
      URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)
  else { fail("can't write \(path)") }
  CGImageDestinationAddImage(destination, image, nil)
  if !CGImageDestinationFinalize(destination) { fail("can't write \(path)") }
}

let black = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
let paper = CGColor(srgbRed: 0.937, green: 0.906, blue: 0.851, alpha: 1)
let muted = CGColor(srgbRed: 0.659, green: 0.635, blue: 0.596, alpha: 1)
let yellow = CGColor(srgbRed: 1, green: 0.91, blue: 0, alpha: 1)
let pink = CGColor(srgbRed: 1, green: 0.282, blue: 0.690, alpha: 1)

func textLine(_ text: String, _ font: CTFont) -> CTLine {
  let attributes: [CFString: Any] = [
    kCTFontAttributeName: font, kCTForegroundColorFromContextAttributeName: true,
  ]
  return CTLineCreateWithAttributedString(
    CFAttributedStringCreate(nil, text as CFString, attributes as CFDictionary)!)
}

func width(_ line: CTLine) -> Double { CTLineGetTypographicBounds(line, nil, nil, nil) }

/// The text on as few lines as fit `limit`, broken at spaces.
func wrapped(_ text: String, _ font: CTFont, limit: Double) -> [String] {
  var lines: [String] = []
  for word in text.split(separator: " ") {
    if let last = lines.last, width(textLine("\(last) \(word)", font)) <= limit {
      lines[lines.count - 1] = "\(last) \(word)"
    } else {
      lines.append(String(word))
    }
  }
  return lines
}

/// What `cocktails.json` says about a drink, as far as its card needs it.
struct Cocktail: Decodable {
  struct Pour: Decodable {
    let name: String
    let amount: String?
  }
  let slug: String
  let id: String
  let name: String
  let ingredients: [Pour]
}

/// The drink on black, in a square: centered, and standing at the same height whatever its glass, so a
/// row of them stands on one line.
func portrait(_ recipe: Recipe, pixels: Int) -> CGImage {
  let request = PlateRequest(
    spec: PlateSpec(recipe: recipe), style: .riso,
    layout: .glass(PlateFraming(aspect: 1, padding: 0.06)), ground: .black.clear, pixelWidth: pixels
  )
  guard let plate = PlateRenderer.image(request) else { fail("can't draw \(recipe.id)") }
  let drink = trimmed(plate)
  let side = Double(pixels), margin = side * 0.06
  let scale = (side - 2 * margin) / Double(max(drink.width, drink.height))
  let size = CGSize(width: Double(drink.width) * scale, height: Double(drink.height) * scale)
  let context = canvas(pixels, pixels, opaque: true)
  context.setFillColor(black)
  context.fill(CGRect(x: 0, y: 0, width: side, height: side))
  context.draw(
    drink, in: CGRect(origin: CGPoint(x: (side - size.width) / 2, y: margin), size: size))
  guard let image = context.makeImage() else { fail("no image") }
  return image
}

/// The link preview: the drink, its name in the riso title style, and its measures.
func card(_ cocktail: Cocktail, drink: CGImage) -> CGContext {
  let context = canvas(1200, 630, opaque: true)
  context.setFillColor(black)
  context.fill(CGRect(x: 0, y: 0, width: 1200, height: 630))
  context.draw(drink, in: CGRect(x: -10, y: 15, width: 600, height: 600))
  let left = 580.0, limit = 1200 - 56 - left

  var size = 108.0
  var font = PlateTypeface.condensed.font(size: size)
  var title = wrapped(cocktail.name.uppercased(), font, limit: limit)
  while size > 60, title.count > 2 || title.contains(where: { width(textLine($0, font)) > limit }) {
    size -= 4
    font = PlateTypeface.condensed.font(size: size)
    title = wrapped(cocktail.name.uppercased(), font, limit: limit)
  }

  let shown = cocktail.ingredients.count > 6 ? 5 : cocktail.ingredients.count
  let more = cocktail.ingredients.count - shown
  let row = 46.0, gap = 44.0
  let amountFont = PlateTypeface.condensed.font(size: 36)
  let nameFont = PlateTypeface.mono.font(size: 25)
  let cap = CTFontGetCapHeight(font)
  let height =
    cap + Double(title.count - 1) * size * 0.92 + gap + Double(shown + (more > 0 ? 1 : 0)) * row
  var y = (630 + height) / 2 - cap
  for text in title {
    let line = textLine(text, font)
    context.setFillColor(pink)
    context.textPosition = CGPoint(x: left + size * 0.035, y: y - size * 0.025)
    CTLineDraw(line, context)
    context.setFillColor(paper)
    context.textPosition = CGPoint(x: left, y: y)
    CTLineDraw(line, context)
    y -= size * 0.92
  }
  y += size * 0.92 - gap - 28

  let amounts = cocktail.ingredients.prefix(shown).map { textLine($0.amount ?? "", amountFont) }
  let column = min(190, (amounts.map { width($0) }.max() ?? 0) + 22)
  for (amount, pour) in zip(amounts, cocktail.ingredients) {
    context.setFillColor(yellow)
    context.textPosition = CGPoint(x: left, y: y)
    CTLineDraw(amount, context)
    context.setFillColor(paper)
    let start = left + max(column, width(amount) + 16)
    let ellipsis = textLine("…", nameFont)
    let name = textLine(pour.name, nameFont)
    context.textPosition = CGPoint(x: start, y: y)
    CTLineDraw(
      CTLineCreateTruncatedLine(name, 1200 - 40 - start, .end, ellipsis) ?? name, context)
    y -= row
  }
  if more > 0 {
    context.setFillColor(muted)
    context.textPosition = CGPoint(x: left, y: y)
    CTLineDraw(textLine("and \(more) more", nameFont), context)
  }
  return context
}

let arguments = CommandLine.arguments
switch arguments.dropFirst().first {
case "drinks" where arguments.count >= 6:
  guard let pixels = Double(arguments[3]), let gap = Double(arguments[4]) else {
    fail("bad height or gap")
  }
  let drinks = arguments[5...].map { Drink($0, pixels: pixels) }
  let context = canvas(
    Int(width(drinks, tallest: pixels, gap: gap).rounded(.up)), Int(pixels), opaque: false)
  draw(drinks, in: context, x: 0, y: 0, tallest: pixels, gap: gap)
  write(context, to: arguments[2])

case "card" where arguments.count >= 5:
  let size = CGSize(width: 1200, height: 630)
  let context = canvas(1200, 630, opaque: true)
  context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
  context.fill(CGRect(origin: .zero, size: size))

  // The app's riso title: condensed caps in paper over an offset pink second ink.
  let fontSize = 132.0
  let font = PlateTypeface.condensed.font(size: fontSize)
  var baseline = size.height - 60 - CTFontGetCapHeight(font)
  for text in arguments[3].uppercased().split(separator: "|") {
    let attributes: [CFString: Any] = [
      kCTFontAttributeName: font, kCTForegroundColorFromContextAttributeName: true,
    ]
    let line = CTLineCreateWithAttributedString(
      CFAttributedStringCreate(nil, String(text) as CFString, attributes as CFDictionary)!)
    let x = (size.width - CTLineGetTypographicBounds(line, nil, nil, nil)) / 2
    context.setFillColor(CGColor(srgbRed: 1, green: 0.282, blue: 0.690, alpha: 1))
    context.textPosition = CGPoint(x: x + fontSize * 0.035, y: baseline - fontSize * 0.025)
    CTLineDraw(line, context)
    context.setFillColor(CGColor(srgbRed: 0.937, green: 0.906, blue: 0.851, alpha: 1))
    context.textPosition = CGPoint(x: x, y: baseline)
    CTLineDraw(line, context)
    baseline -= fontSize * 0.92
  }

  let tallest = 270.0, gap = 0.1
  let drinks = arguments[4...].map { Drink($0, pixels: tallest * 2) }
  draw(
    drinks, in: context, x: (size.width - width(drinks, tallest: tallest, gap: gap)) / 2, y: 44,
    tallest: tallest, gap: gap)
  write(context, to: arguments[2])

case "icon" where arguments.count >= 5:
  guard let pixels = Int(arguments[3]) else { fail("bad size") }
  let context = canvas(pixels, pixels, opaque: true)
  let square = CGRect(x: 0, y: 0, width: pixels, height: pixels)
  context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
  context.fill(square)
  for path in arguments[4...] {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
      let layer = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else { fail("no layer \(path)") }
    context.draw(layer, in: square)
  }
  write(context, to: arguments[2])

case "favicon" where arguments.count == 5:
  guard let pixels = Int(arguments[3]) else { fail("bad size") }
  let side = 1024.0, padding = 110.0, light = 1.45
  let context = canvas(Int(side), Int(side), opaque: true)
  context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
  context.fill(CGRect(x: 0, y: 0, width: side, height: side))
  let drink = Drink(arguments[4], pixels: side)
  let shape = drink.size(tallest: 1)
  let scale = (side - 2 * padding) / max(shape.width, shape.height)
  let size = CGSize(width: shape.width * scale, height: shape.height * scale)
  context.draw(
    drink.image,
    in: CGRect(
      origin: CGPoint(x: (side - size.width) / 2, y: (side - size.height) / 2), size: size))
  if let data = context.data {
    let count = context.bytesPerRow * Int(side)
    let bytes = data.bindMemory(to: UInt8.self, capacity: count)
    for i in 0..<count { bytes[i] = UInt8(min(255, Double(bytes[i]) * light)) }
  }
  guard let icon = context.makeImage() else { fail("no icon") }
  let small = canvas(pixels, pixels, opaque: false)
  let bounds = CGRect(x: 0, y: 0, width: pixels, height: pixels)
  let radius = Double(pixels) * 0.22
  small.addPath(
    CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil))
  small.clip()
  small.draw(icon, in: bounds)
  write(small, to: arguments[2])

case "cocktails" where arguments.count == 4:
  guard let data = FileManager.default.contents(atPath: arguments[2]),
    let cocktails = try? JSONDecoder().decode([Cocktail].self, from: data)
  else { fail("can't read \(arguments[2])") }
  let folder = arguments[3]
  DispatchQueue.concurrentPerform(iterations: cocktails.count) { index in
    let cocktail = cocktails[index]
    guard let recipe = recipes.first(where: { $0.id == cocktail.id }) else {
      fail("no seed recipe \(cocktail.id)")
    }
    let drink = portrait(recipe, pixels: 1200)
    write(drink, to: "\(folder)/\(cocktail.slug).png")
    write(card(cocktail, drink: drink), to: "\(folder)/\(cocktail.slug)-card.png")
  }

default:
  fail("usage: plate-art drinks|card|icon|favicon|cocktails … (see main.swift)")
}
