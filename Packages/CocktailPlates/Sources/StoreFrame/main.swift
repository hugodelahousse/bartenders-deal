// Composes the App Store screenshot frames (`scripts/store-shots`): a captioned riso print, a
// headline over the device screenshot, at the display size App Store Connect asks for: the 6.9"
// iPhone (1320×2868) or the 13" iPad (2064×2752), both portrait, or iPhone Duo open as a book
// (2853×2007, its inner display on its side).
//
//   store-frame simulator <frames.json> [device]       the simulator a device's set is shot on
//   store-frame plan <frames.json> [device]            the shots to take: name, route, actions…
//   store-frame render <frames.json> <shots> <out> [paper|dark] [device]
//                                                      one opaque PNG per frame
//
// device is a key of the manifest's `devices` (default iphone). A frame's `ipad` (or other
// device) object overrides its route, actions, overlay or captions on that device, or skips it.
// `plan` prints one tab-separated line per shot, so the script needs no JSON parser. A frame's
// shot is `<shots>/<id>.png`, its overlay `<shots>/<id>-overlay.png`.
import CocktailPlates
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct Manifest: Decodable {
  struct Overlay: Decodable {
    let route: String
    var `do`: [String]?
    /// x, y, width, height in device pixels, from the top left.
    let crop: [Double]
  }
  /// A frame as one device shows it: anything left out is the frame's own (the iPhone's).
  struct Variant: Decodable {
    var headline: String?
    var subline: String?
    var route: String?
    var `do`: [String]?
    var overlay: Overlay?
    /// Leave the frame out of this device's set.
    var skip: Bool?
  }
  struct Frame: Decodable {
    let id: String
    var headline: String
    var subline: String
    var route: String
    var `do`: [String]?
    var overlay: Overlay?
    var ipad: Variant?
    var duo: Variant?

    /// The frame on `device`, or nil when that device's set leaves it out.
    func on(_ device: String) -> Frame? {
      let variant: Variant?
      switch device {
      case "ipad": variant = ipad
      case "duo": variant = duo
      default: variant = nil
      }
      guard let variant else { return self }
      if variant.skip == true { return nil }
      var frame = self
      frame.headline = variant.headline ?? headline
      frame.subline = variant.subline ?? subline
      if let route = variant.route {
        // Another screen: its own actions and overlay, none of the iPhone's.
        frame.route = route
        frame.do = variant.do
        frame.overlay = variant.overlay
      } else {
        frame.do = variant.do ?? self.do
        frame.overlay = variant.overlay ?? overlay
      }
      return frame
    }
  }
  struct Device: Decodable {
    /// scripts/shot's --device.
    let simulator: String
    /// The PNG's width and height, App Store Connect's size for the display.
    let canvas: [Double]
  }
  /// "paper" (the riso plates' paper) or "dark" (the app's own ground). Default paper.
  var ground: String?
  let devices: [String: Device]
  let frames: [Frame]
}

func fail(_ message: String) -> Never {
  FileHandle.standardError.write(Data("store-frame: \(message)\n".utf8))
  exit(1)
}

let arguments = CommandLine.arguments
guard arguments.count >= 3, let data = FileManager.default.contents(atPath: arguments[2]) else {
  fail(
    "usage: store-frame simulator|plan <frames.json> [device] | render <frames.json> <shots dir>"
      + " <out dir> [paper|dark] [device]")
}
let manifest: Manifest
do { manifest = try JSONDecoder().decode(Manifest.self, from: data) } catch {
  fail("can't read \(arguments[2]): \(error)")
}

/// The optional trailing arguments: a ground name and a device name, in any order.
let options = arguments.dropFirst(arguments[1] == "render" ? 5 : 3)
let deviceName = options.first { manifest.devices[$0] != nil } ?? "iphone"
guard let device = manifest.devices[deviceName] else { fail("no \(deviceName) in devices") }
if let unknown = options.first(where: {
  manifest.devices[$0] == nil && !["paper", "dark"].contains($0)
}) {
  fail("unknown device or ground \(unknown) (devices: \(manifest.devices.keys.sorted()))")
}
let frames = manifest.frames.compactMap { $0.on(deviceName) }

// MARK: simulator, plan

if arguments[1] == "simulator" {
  print(device.simulator)
  exit(0)
}
if arguments[1] == "plan" {
  for frame in frames {
    print(([frame.id, frame.route] + (frame.do ?? [])).joined(separator: "\t"))
    if let overlay = frame.overlay {
      print(([frame.id + "-overlay", overlay.route] + (overlay.do ?? [])).joined(separator: "\t"))
    }
  }
  exit(0)
}
guard arguments[1] == "render", (5...7).contains(arguments.count) else { fail("unknown command") }

// MARK: render

guard device.canvas.count == 2 else { fail("\(deviceName): canvas is [width, height]") }
let canvas = CGSize(width: device.canvas[0], height: device.canvas[1])

/// Where things go on a device's canvas, in canvas pixels unless noted.
struct Layout {
  var titleSize: Double, titleTop: Double, titleMargin: Double
  var subSize: Double, subGap: Double, subMargin: Double
  /// The screen's width, its gap below the subline and its highest top.
  var screenWidth: Double, screenGap: Double, screenTop: Double
  var bezel: Double
  /// The display's corner radius, in the shot's pixels.
  var cornerRadius: Double
  /// A piece of the shot to paint over with the pixel just left of it (shot pixels, top left):
  /// iPadOS draws its window-resize grip in the bottom right corner.
  var cover: CGRect?
  /// The overlay's side margin and top; its corner radius in the crop's pixels.
  var overlayMargin: Double, overlayTop: Double, overlayRadius: Double

  /// The 6.9" iPhone: the layout the set was designed on.
  static let iphone = Layout(
    titleSize: 148, titleTop: 150, titleMargin: 160, subSize: 40, subGap: 44, subMargin: 220,
    screenWidth: 1040, screenGap: 90, screenTop: 620, bezel: 26, cornerRadius: 62 * 3,
    cover: nil, overlayMargin: 100, overlayTop: 90, overlayRadius: 76)
  /// The 13" iPad, portrait: wider type with the same measure, the iPad running off the bottom.
  static let ipad = Layout(
    titleSize: 200, titleTop: 170, titleMargin: 300, subSize: 54, subGap: 56, subMargin: 440,
    screenWidth: 1560, screenGap: 110, screenTop: 690, bezel: 34, cornerRadius: 18 * 2,
    cover: CGRect(x: 1990, y: 2685, width: 74, height: 67), overlayMargin: 150,
    overlayTop: 40, overlayRadius: 56)
  /// iPhone Duo open as a book: its inner display, landscape, both pages side by side.
  static let duo = Layout(
    titleSize: 190, titleTop: 120, titleMargin: 400, subSize: 54, subGap: 50, subMargin: 700,
    screenWidth: 2240, screenGap: 100, screenTop: 480, bezel: 34, cornerRadius: 110,
    cover: nil, overlayMargin: 300, overlayTop: 40, overlayRadius: 56)
}
let layout: Layout
switch deviceName {
case "iphone": layout = .iphone
case "ipad": layout = .ipad
case "duo": layout = .duo
default: fail("no layout for \(deviceName)")
}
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
  var low = 0.0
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
  guard
    let context = CGContext(
      data: nil, width: Int(canvas.width), height: Int(canvas.height), bitsPerComponent: 8,
      bytesPerRow: 0, space: srgb, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
  else { fail("no context") }
  context.interpolationQuality = .high
  context.setFillColor(ground.page)
  context.fill(CGRect(origin: .zero, size: canvas))

  // Headline: the riso titles' condensed caps over an offset pink second ink, as in the app.
  let titleSize = layout.titleSize
  let titleFont = PlateTypeface.condensed.font(size: titleSize)
  let title = balanced(
    frame.headline.uppercased(), font: titleFont, width: canvas.width - layout.titleMargin)
  var bottom = drawLines(
    title, in: context, top: layout.titleTop, leading: titleSize * 0.94,
    ascent: CTFontGetCapHeight(titleFont),
    fill: ground.ink, offset: CGSize(width: titleSize * 0.035, height: titleSize * 0.025),
    offsetFill: pink)

  let subSize = layout.subSize
  let subFont = PlateTypeface.mono.font(size: subSize)
  let sub = balanced(frame.subline, font: subFont, width: canvas.width - layout.subMargin)
  bottom = drawLines(
    sub, in: context, top: bottom + layout.subGap, leading: subSize * 1.35,
    ascent: CTFontGetAscent(subFont),
    fill: ground.subInk)

  // The phone: the screenshot in a dark bezel, running off the bottom edge.
  let shot = loadImage("\(shots)/\(frame.id).png")
  // A shot the other way round from the canvas is the wrong display: a closed iPhone Duo lights
  // its outer, portrait one.
  guard (shot.width > shot.height) == (canvas.width > canvas.height) else {
    fail(
      "\(frame.id): a \(shot.width)×\(shot.height) shot for a \(Int(canvas.width))×"
        + "\(Int(canvas.height)) frame. Is the iPhone Duo open?")
  }
  let screenWidth = layout.screenWidth
  let scale = screenWidth / Double(shot.width)
  let screenHeight = Double(shot.height) * scale
  let bezel = layout.bezel
  let screenTop = max(bottom + layout.screenGap, layout.screenTop)
  let screen = CGRect(
    x: (canvas.width - screenWidth) / 2, y: canvas.height - screenTop - screenHeight,
    width: screenWidth, height: screenHeight)
  let body = screen.insetBy(dx: -bezel, dy: -bezel)
  let screenRadius = layout.cornerRadius * scale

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
  if let cover = layout.cover,
    let pixel = shot.cropping(to: CGRect(x: cover.minX - 1, y: cover.minY, width: 1, height: 1))
  {
    context.interpolationQuality = .none
    context.draw(
      pixel,
      in: CGRect(
        x: screen.minX + cover.minX * scale, y: screen.maxY - cover.maxY * scale,
        width: cover.width * scale, height: cover.height * scale))
    context.interpolationQuality = .high
  }
  context.restoreGState()

  // Overlay: a piece of a second shot (the Live Activity) floating over the phone's lower half.
  if let overlay = frame.overlay, overlay.crop.count == 4 {
    let source = loadImage("\(shots)/\(frame.id)-overlay.png")
    let crop = CGRect(
      x: overlay.crop[0], y: overlay.crop[1], width: overlay.crop[2], height: overlay.crop[3])
    guard let piece = source.cropping(to: crop) else { fail("bad crop for \(frame.id)") }
    let pieceWidth = canvas.width - layout.overlayMargin
    let pieceHeight = crop.height * pieceWidth / crop.width
    let rect = CGRect(
      x: (canvas.width - pieceWidth) / 2, y: layout.overlayTop, width: pieceWidth,
      height: pieceHeight)
    let radius = layout.overlayRadius * pieceWidth / crop.width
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
// An optional argument overrides the manifest's ground, to compare the two.
let groundName = options.first { ["paper", "dark"].contains($0) } ?? manifest.ground ?? "paper"
let ground: Ground
switch groundName {
case "paper": ground = .paper
case "dark": ground = .dark
default: fail("unknown ground \(groundName) (paper or dark)")
}
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
for frame in frames {
  let image = render(frame, shots: shotsDir, ground: ground)
  let url = URL(fileURLWithPath: outDir).appending(path: "\(frame.id).png")
  guard
    let destination = CGImageDestinationCreateWithURL(
      url as CFURL, UTType.png.identifier as CFString, 1, nil)
  else { fail("can't write \(url.path)") }
  CGImageDestinationAddImage(destination, image, nil)
  if !CGImageDestinationFinalize(destination) { fail("can't write \(url.path)") }
  print(url.path)
}
