import CatalogKit
import CoreGraphics
import Foundation
import ImageIO
import Synchronization
import Testing
import UniformTypeIdentifiers

@testable import CocktailPlates

@Suite struct CatalogArtTests {
  static let catalog = try! Catalog.bundled()

  @Test func everyItemHasItsOwnArt() {
    let missing = Self.catalog.items.filter { CatalogArtSpec.byID[$0.id] == nil }.map(\.id)
    #expect(missing.isEmpty, "no art for \(missing)")
  }

  /// Labels carry a generic word, never a product: none may contain the first word of a
  /// bottling the catalog lists as a reference (its maker, mostly), except words that are also
  /// generic ("Amaro Nonino", "Old Overholt").
  @Test func labelsNameNoBrands() {
    let generic: Set = ["AMARO", "AMARGO", "CHERRY", "OLD", "BRUT", "PROSECCO"]
    let brands = Set(
      Self.catalog.items.flatMap(\.references).compactMap {
        $0.split(separator: " ").first.map { $0.uppercased() }
      }
    ).union(["CAMPARI", "APEROL", "CHARTREUSE", "ANGOSTURA", "COINTREAU", "LILLET", "PIMM'S"])
      .subtracting(generic)
    for item in Self.catalog.items {
      guard let word = CatalogArtSpec(item: item).label?.word else { continue }
      for token in word.split(separator: " ") {
        #expect(!brands.contains(String(token)), "\(item.id) label \(word) names a brand")
      }
    }
  }

  @Test(
    arguments: ["cat.campari", "cat.lime", "cat.coffee", "cat.salt", "cat.cocktail-cherries"],
    PlateArtStyle.allCases)
  func rendersAtSize(_ id: String, style: PlateArtStyle) throws {
    let item = try #require(Self.catalog.item(id))
    let request = CatalogArtRequest(item: item, style: style, pixelHeight: 240)
    let image = try #require(CatalogArtRenderer.image(request))
    #expect(image.width == 160 && image.height == 240)
    // Something is drawn, and the corners stay ground.
    let px = try #require(Self.bytes(image))
    #expect(px.max()! > 120)
    #expect(px[0..<3].allSatisfy { $0 < 8 })
  }

  @Test func allRisoThumbnailsFitTheIngredientRow() throws {
    // 58 points at the catalog's 3× render scale. Check the visible pixels,
    // including projected caps, highlights, leaves and label flourishes.
    for item in Self.catalog.items {
      let request = CatalogArtRequest(item: item, style: .riso, pixelHeight: 174)
      let image = try #require(CatalogArtRenderer.image(request))
      let px = try #require(Self.bytes(image))
      var left = image.width, right = 0, top = image.height, bottom = 0
      for i in stride(from: 0, to: px.count, by: 4) where max(px[i], px[i + 1], px[i + 2]) >= 12 {
        let x = (i / 4) % image.width, y = (i / 4) / image.width
        left = min(x, left)
        right = max(x, right)
        top = min(y, top)
        bottom = max(y, bottom)
      }
      #expect(left > 0 && right < image.width - 1, "\(item.id)")
      #expect(top > 0 && bottom < image.height - 1, "\(item.id)")
      #expect(right - left >= 30 && bottom - top >= 40, "\(item.id)")
      #expect(abs(top + bottom - image.height) < 19, "\(item.id)")
    }
  }

  @Test func stylesDrawDifferently() throws {
    let spec = CatalogArtSpec(item: Self.catalog.item("cat.campari")!)
    let riso = try #require(
      CatalogArtRenderer.image(CatalogArtRequest(spec, style: .riso, pixelHeight: 144))
        .flatMap { Self.bytes($0) })
    let engraved = try #require(
      CatalogArtRenderer.image(CatalogArtRequest(spec, style: .engraved, pixelHeight: 144))
        .flatMap { Self.bytes($0) })
    #expect(riso != engraved)
  }

  /// Engraved lines get heavier in small slots so they don't fade out, and never lighter than
  /// at detail size.
  @Test func engravedLinesThickenWhenSmall() {
    let spec = CatalogArtSpec(item: Self.catalog.item("cat.campari")!)
    let row = CatalogArtBuilder(spec, style: .engraved, pixelHeight: 174).weight
    let detail = CatalogArtBuilder(spec, style: .engraved, pixelHeight: 630).weight
    let huge = CatalogArtBuilder(spec, style: .engraved, pixelHeight: 2000).weight
    #expect(row > 1.8 && row <= 2.4)
    #expect(detail == 1 && huge == 1)
    #expect(CatalogArtBuilder(spec, style: .riso, pixelHeight: 174).weight == 1)
  }

  @Test func deterministic() throws {
    let request = CatalogArtRequest(
      CatalogArtSpec(item: Self.catalog.item("cat.gin.london-dry")!), pixelHeight: 144)
    let a = try #require(CatalogArtRenderer.image(request).flatMap { Self.bytes($0) })
    let b = try #require(CatalogArtRenderer.image(request).flatMap { Self.bytes($0) })
    #expect(a == b)
  }

  @Test func transparentGround() throws {
    let request = CatalogArtRequest(
      CatalogArtSpec(item: Self.catalog.item("cat.rum.white")!), pixelHeight: 144)
    let image = try #require(
      CatalogArtRenderer.image(request).flatMap(CatalogArtRenderer.transparent))
    #expect(image.alphaInfo == .premultipliedFirst)
    let px = try #require(Self.bytes(image, alpha: true))
    // BGRA: the corner is clear, the middle of the bottle isn't.
    #expect(px[3] == 0)
    let mid = ((image.height / 2) * image.width + image.width / 2) * 4
    #expect(px[mid + 3] > 0)
  }

  @Test(arguments: ["cat.sugar", "cat.spices"])
  func dryIngredientsStayOpaque(_ id: String) throws {
    let item = try #require(Self.catalog.item(id))
    let request = CatalogArtRequest(item: item, style: .riso, pixelHeight: 300)
    let image = try #require(CatalogArtCache(directory: nil).imageNow(request))
    let px = try #require(Self.bytes(image, alpha: true))
    #expect(px[3] == 0)
    // Above the jar label or across the mound, including the bowl's back lip.
    let y = id == "cat.sugar" ? 130 : 142
    for x in 55...145 {
      #expect(px[(y * image.width + x) * 4 + 3] == 255)
    }
  }

  @Test func cachesOnceAndOnDisk() async throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(
      "catalog-art-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: dir) }
    let calls = Mutex(0)
    let render: @Sendable (CatalogArtRequest) -> CGImage? = {
      calls.withLock { $0 += 1 }
      return CatalogArtRenderer.image($0)
    }
    let request = CatalogArtRequest(
      CatalogArtSpec(item: Self.catalog.item("cat.cognac")!), pixelHeight: 144)
    let cache = CatalogArtCache(directory: dir, render: render)
    _ = try #require(await cache.image(request))
    _ = try #require(await cache.image(request))
    #expect(calls.withLock { $0 } == 1)
    let fresh = CatalogArtCache(directory: dir, render: render)
    let image = try #require(fresh.imageNow(request))
    #expect(calls.withLock { $0 } == 1)
    #expect(image.width == 96 && image.height == 144)
  }

  @Test func heightsSnapToBuckets() {
    #expect(CatalogArtRequest.bucketedHeight(100) == 144)
    #expect(CatalogArtRequest.bucketedHeight(144) == 144)
    #expect(CatalogArtRequest.bucketedHeight(145) == 192)
  }

  /// Every item's art, for looking at: `CATALOG_ART_SHEET=<dir> swift test --filter contactSheet`
  /// writes one JPEG per item and an `index.html` showing them on a dark page. Optional:
  /// `CATALOG_ART_STYLE=engraved` (default riso), `CATALOG_ART_HEIGHT=<pixels>` (default 360),
  /// `CATALOG_ART_ONLY=<id substring>`.
  @Test(.enabled(if: ProcessInfo.processInfo.environment["CATALOG_ART_SHEET"] != nil))
  func contactSheet() throws {
    let dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["CATALOG_ART_SHEET"]!)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let env = ProcessInfo.processInfo.environment
    let only = env["CATALOG_ART_ONLY"]
    let style = env["CATALOG_ART_STYLE"].flatMap(PlateArtStyle.init(rawValue:)) ?? .riso
    let height = env["CATALOG_ART_HEIGHT"].flatMap(Int.init) ?? 360
    var cells = ""
    for item in Self.catalog.items where only.map({ item.id.contains($0) }) ?? true {
      let request = CatalogArtRequest(item: item, style: style, pixelHeight: height)
      let image = try #require(CatalogArtRenderer.image(request))
      let file = item.id + ".jpg"
      let dest = try #require(
        CGImageDestinationCreateWithURL(
          dir.appendingPathComponent(file) as CFURL, UTType.jpeg.identifier as CFString, 1, nil))
      CGImageDestinationAddImage(
        dest, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
      #expect(CGImageDestinationFinalize(dest))
      cells +=
        "<figure><img src=\"\(dir.appendingPathComponent(file).path)\"><figcaption>\(item.name)</figcaption></figure>\n"
    }
    let html = """
      <!doctype html><meta charset="utf-8"><title>Catalog art</title>
      <style>body{background:#0e0d12;color:#efe7d9;font:12px -apple-system,sans-serif;margin:16px}
      main{display:grid;grid-template-columns:repeat(auto-fill,minmax(120px,1fr));gap:12px}
      figure{margin:0}img{width:100%;display:block;mix-blend-mode:screen}
      figcaption{margin-top:4px;opacity:.8}</style><main>
      \(cells)</main>
      """
    try html.write(to: dir.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
  }

  static func bytes(_ image: CGImage, alpha: Bool = false) -> [UInt8]? {
    let w = image.width, h = image.height
    var px = [UInt8](repeating: 0, count: w * h * 4)
    let ok = px.withUnsafeMutableBytes { buf -> Bool in
      guard
        let ctx = CGContext(
          data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
          space: CGColorSpace(name: CGColorSpace.sRGB)!,
          bitmapInfo: (alpha
            ? CGImageAlphaInfo.premultipliedFirst.rawValue
            : CGImageAlphaInfo.noneSkipFirst.rawValue) | CGBitmapInfo.byteOrder32Little.rawValue)
      else { return false }
      ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
      return true
    }
    return ok ? px : nil
  }
}
