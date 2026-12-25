// Composes the App Store screenshot frames (`scripts/store-shots`): a captioned riso print, a
// headline over the device screenshot, at the 6.9" display size App Store Connect asks for.
//
//   store-frame plan <frames.json>                     the shots to take: name, route, actions…
//   store-frame render <frames.json> <shots> <out> [paper|dark]
//                                                      one PNG per frame, opaque, 1320×2868
//   --locale fr (either command)                       the frames' `fr` captions and actions
//
// `plan` prints one tab-separated line per shot, so the script needs no JSON parser. A frame's
// shot is `<shots>/<id>.png`, its overlay `<shots>/<id>-overlay.png`.
import CocktailPlates
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct Manifest: Decodable {
  /// A frame's words in one language, and the actions its shot takes when they differ (typing).
  struct Caption: Decodable {
    let headline: String
    let subline: String
    var `do`: [String]?
  }
  struct Frame: Decodable {
    struct Overlay: Decodable {
      let route: String
      var `do`: [String]?
      /// x, y, width, height in device pixels, from the top left.
      let crop: [Double]
    }
    let id: String
    let headline: String
    let subline: String
    let route: String
    var `do`: [String]?
    var overlay: Overlay?
    /// The French (France) captions: `--locale fr`.
    var fr: Caption?

    /// The captions and shot actions for `locale` (nil: English, the frame's own).
    func caption(_ locale: String?) -> Caption {
      switch locale {
      case nil, "en": return Caption(headline: headline, subline: subline, do: self.do)
      case "fr":
        guard let fr else { fail("\(id) has no fr captions") }
        return Caption(headline: fr.headline, subline: fr.subline, do: fr.do ?? self.do)
      case let other?: fail("no captions for locale \(other) (fr, or none for English)")
      }
    }
  }
  /// "paper" (the riso plates' paper) or "dark" (the app's own ground). Default paper.
  var ground: String?
  let frames: [Frame]
}

func fail(_ message: String) -> Never {
  FileHandle.standardError.write(Data("store-frame: \(message)\n".utf8))
  exit(1)
}

// `--locale <lang>` may come anywhere; the rest are positional.
let (arguments, locale): ([String], String?) = {
  var arguments = CommandLine.arguments
  guard let flag = arguments.firstIndex(of: "--locale") else { return (arguments, nil) }
  guard flag + 1 < arguments.count else { fail("--locale needs a language, e.g. fr") }
  let locale = arguments[flag + 1]
  arguments.removeSubrange(flag...(flag + 1))
  return (arguments, locale)
}()
guard arguments.count >= 3, let data = FileManager.default.contents(atPath: arguments[2]) else {
  fail("usage: store-frame plan <frames.json> | render <frames.json> <shots dir> <out dir>")
}
let manifest: Manifest
do { manifest = try JSONDecoder().decode(Manifest.self, from: data) } catch {
  fail("can't read \(arguments[2]): \(error)")
}

// MARK: plan

if arguments[1] == "plan" {
  for frame in manifest.frames {
    print(([frame.id, frame.route] + (frame.caption(locale).do ?? [])).joined(separator: "\t"))
    if let overlay = frame.overlay {
      print(([frame.id + "-overlay", overlay.route] + (overlay.do ?? [])).joined(separator: "\t"))
    }
  }
  exit(0)
}
guard arguments[1] == "render", (5...6).contains(arguments.count) else { fail("unknown command") }

// MARK: render

/// App Store Connect's 6.9" iPhone size (iPhone 17 Pro Max), portrait.
let canvas = CGSize(width: 1320, height: 2868)
let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32, _ alpha: Double = 1) -> CGColor {
  CGColor(
    srgbRed: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
    blue: Double(hex & 0xFF) / 255, alpha: alpha)
}
// RisoPalette (AppFeatures): soy-black stock, fluorescent pink.
let stock = color(0x0E0D12)
let pink = color(0xFF48B0)

/// The page the phone sits on, and the inks that go with it.
struct Ground {
  let page: CGColor, ink: CGColor, subInk: CGColor, shadow: CGColor, body: CGColor, rim: CGColor

  static let paper = Ground(
    page: color(0xEFE7D9), ink: color(0x0E0D12), subInk: color(0x0E0D12, 0.72),
    shadow: color(0x0E0D12, 0.35), body: color(0x1B1A20), rim: color(0x4A4752))
  /// The app's riso skin: paper caps on soy-black stock, the phone set off by a lighter rim.
  static let dark = Ground(
    page: color(0x0E0D12), ink: color(0xEFE7D9), subInk: color(0xEFE7D9, 0.7),
    shadow: color(0x000000, 0.8), body: color(0x1F1E25), rim: color(0x5A5764))
}

func loadImage(_ path: String) -> CGImage {
  guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
    let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
  else { fail("missing shot \(path)") }
  return image
}

func roundedRect(_ rect: CGRect, _ radius: Double) -> CGPath {
  CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

/// Lines of `text` wrapped to `width`, top to bottom.
func wrap(_ text: String, font: CTFont, width: Double, kern: Double = 0) -> [CTLine] {
  let attributes: [CFString: Any] = [
    kCTFontAttributeName: font, kCTForegroundColorFromContextAttributeName: true,
    kCTKernAttributeName: kern,
  ]
  let string = CFAttributedStringCreate(nil, text as CFString, attributes as CFDictionary)!
  let typesetter = CTTypesetterCreateWithAttributedString(string)
  var lines: [CTLine] = []
  var start = 0
  let length = CFAttributedStringGetLength(string)
  while start < length {
    let count = CTTypesetterSuggestLineBreak(typesetter, start, width)
    lines.append(CTTypesetterCreateLine(typesetter, CFRange(location: start, length: count)))
    start += count
  }
  return lines
}

/// `wrap`, at the narrowest width that still takes as few lines, so lines come out even
/// ("YOUR BAR, / BOTTLE BY BOTTLE", not an orphan "BOTTLE").
func balanced(_ text: String, font: CTFont, width maxWidth: Double, kern: Double = 0) -> [CTLine] {
  let lines = wrap(text, font: font, width: maxWidth, kern: kern)
  guard lines.count > 1 else { return lines }
  // Never narrower than the longest word, or the break lands inside it ("PHOTOGRAPHI / EZ").
  var low =
    text.split(separator: " ").map { word in
      width(wrap(String(word), font: font, width: .greatestFiniteMagnitude, kern: kern)[0])
    }.max() ?? 0
  low += 1
  var high = maxWidth
  while high - low > 2 {
    let mid = (low + high) / 2
    if wrap(text, font: font, width: mid, kern: kern).count > lines.count {
      low = mid
    } else {
      high = mid
    }
  }
  return wrap(text, font: font, width: high, kern: kern)
}

/// Fails if Core Text set any of `lines` in another family than `font`'s: a letter the caption
/// face lacks (an accented capital, a no-break space) would come out in a fallback font.
func requireFace(_ lines: [CTLine], _ font: CTFont, _ text: String) {
  let family = CTFontCopyFamilyName(font) as String
  for line in lines {
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
      let attributes = CTRunGetAttributes(run) as NSDictionary
      let used = attributes[kCTFontAttributeName] as! CTFont
      if CTFontCopyFamilyName(used) as String != family {
        fail("\"\(text)\" falls back to \(CTFontCopyFamilyName(used)) (not in \(family))")
      }
    }
  }
}

func width(_ line: CTLine) -> Double {
  CTLineGetTypographicBounds(line, nil, nil, nil) - CTLineGetTrailingWhitespaceWidth(line)
}

/// Draws centred lines from `top` (distance from the canvas top), returns the bottom.
func drawLines(
  _ lines: [CTLine], in context: CGContext, top: Double, leading: Double, ascent: Double,
  fill: CGColor, offset: CGSize? = nil, offsetFill: CGColor? = nil
) -> Double {
  var baseline = top + ascent
  for line in lines {
    let x = (canvas.width - width(line)) / 2
    if let offset, let offsetFill {
      context.setFillColor(offsetFill)
      context.textPosition = CGPoint(
        x: x + offset.width, y: canvas.height - baseline - offset.height)
      CTLineDraw(line, context)
    }
    context.setFillColor(fill)
    context.textPosition = CGPoint(x: x, y: canvas.height - baseline)
    CTLineDraw(line, context)
    baseline += leading
  }
  return baseline - leading + (leading - ascent) * 0.4
}

func render(_ frame: Manifest.Frame, shots: String, ground: Ground) -> CGImage {
  let caption = frame.caption(locale)
  guard
    let context = CGContext(
      data: nil, width: Int(canvas.width), height: Int(canvas.height), bitsPerComponent: 8,
      bytesPerRow: 0, space: srgb, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
  else { fail("no context") }
  context.interpolationQuality = .high
  context.setFillColor(ground.page)
  context.fill(CGRect(origin: .zero, size: canvas))

  // Headline: the riso titles' condensed caps over an offset pink second ink, as in the app.
  let titleSize = 148.0
  let titleFont = PlateTypeface.condensed.font(size: titleSize)
  // Caps in the caption's language (French keeps its accents: "PRÉPAREZ").
  let title = balanced(
    caption.headline.uppercased(with: Locale(identifier: locale ?? "en")), font: titleFont,
    width: canvas.width - 160)
  requireFace(title, titleFont, caption.headline)
  var bottom = drawLines(
    title, in: context, top: 150, leading: titleSize * 0.94, ascent: CTFontGetCapHeight(titleFont),
    fill: ground.ink, offset: CGSize(width: titleSize * 0.035, height: titleSize * 0.025),
    offsetFill: pink)

  let subSize = 40.0
  let subFont = PlateTypeface.mono.font(size: subSize)
  let sub = balanced(caption.subline, font: subFont, width: canvas.width - 220)
  requireFace(sub, subFont, caption.subline)
  bottom = drawLines(
    sub, in: context, top: bottom + 44, leading: subSize * 1.35, ascent: CTFontGetAscent(subFont),
    fill: ground.subInk)

  // The phone: the screenshot in a dark bezel, running off the bottom edge.
  let shot = loadImage("\(shots)/\(frame.id).png")
  let screenWidth = 1040.0
  let scale = screenWidth / Double(shot.width)
  let screenHeight = Double(shot.height) * scale
  let bezel = 26.0
  let screenTop = max(bottom + 90, 620)
  let screen = CGRect(
    x: (canvas.width - screenWidth) / 2, y: canvas.height - screenTop - screenHeight,
    width: screenWidth, height: screenHeight)
  let body = screen.insetBy(dx: -bezel, dy: -bezel)
  let screenRadius = 62 * 3 * scale  // the 6.9" display's corners, in pixels

  context.saveGState()
  context.setShadow(offset: CGSize(width: 0, height: -24), blur: 80, color: ground.shadow)
  context.addPath(roundedRect(body, screenRadius + bezel))
  context.setFillColor(ground.body)
  context.fillPath()
  context.restoreGState()
  // A hairline lighter rim, so the edge reads on the page.
  context.addPath(roundedRect(body.insetBy(dx: 3, dy: 3), screenRadius + bezel - 3))
  context.setStrokeColor(ground.rim)
  context.setLineWidth(3)
  context.strokePath()

  context.saveGState()
  context.addPath(roundedRect(screen, screenRadius))
  context.clip()
  context.draw(shot, in: screen)
  context.restoreGState()

  // Overlay: a piece of a second shot (the Live Activity) floating over the phone's lower half.
  if let overlay = frame.overlay, overlay.crop.count == 4 {
    let source = loadImage("\(shots)/\(frame.id)-overlay.png")
    let crop = CGRect(
      x: overlay.crop[0], y: overlay.crop[1], width: overlay.crop[2], height: overlay.crop[3])
    guard let piece = source.cropping(to: crop) else { fail("bad crop for \(frame.id)") }
    let pieceWidth = canvas.width - 100
    let pieceHeight = crop.height * pieceWidth / crop.width
    let rect = CGRect(
      x: (canvas.width - pieceWidth) / 2, y: 90, width: pieceWidth, height: pieceHeight)
    let radius = 76.0 * pieceWidth / crop.width
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -30), blur: 90, color: color(0x000000, 0.55))
    context.addPath(roundedRect(rect, radius))
    context.setFillColor(stock)
    context.fillPath()
    context.restoreGState()
    context.saveGState()
    context.addPath(roundedRect(rect, radius))
    context.clip()
    context.draw(piece, in: rect)
    context.restoreGState()
  }

  guard let image = context.makeImage() else { fail("render failed") }
  return image
}

let shotsDir = arguments[3]
let outDir = arguments[4]
// An optional last argument overrides the manifest's ground, to compare the two.
let groundName = arguments.count == 6 ? arguments[5] : manifest.ground ?? "paper"
let ground: Ground
switch groundName {
case "paper": ground = .paper
case "dark": ground = .dark
default: fail("unknown ground \(groundName) (paper or dark)")
}
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
var rendered = 0
for frame in manifest.frames {
  // A frame not shot yet (`scripts/store-shots --only` in a new language) is skipped, said so.
  guard FileManager.default.fileExists(atPath: "\(shotsDir)/\(frame.id).png") else {
    FileHandle.standardError.write(Data("store-frame: skipped \(frame.id), not shot yet\n".utf8))
    continue
  }
  let image = render(frame, shots: shotsDir, ground: ground)
  rendered += 1
  let url = URL(fileURLWithPath: outDir).appending(path: "\(frame.id).png")
  guard
    let destination = CGImageDestinationCreateWithURL(
      url as CFURL, UTType.png.identifier as CFString, 1, nil)
  else { fail("can't write \(url.path)") }
  CGImageDestinationAddImage(destination, image, nil)
  if !CGImageDestinationFinalize(destination) { fail("can't write \(url.path)") }
  print(url.path)
}
if rendered == 0 { fail("no shots in \(shotsDir)") }
