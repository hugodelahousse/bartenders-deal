import CoreGraphics
import Foundation
import Testing

@testable import CocktailPlates

@Suite struct PlateCacheTests {
  let spec = PlateSpec(
    name: "Negroni", glass: .heavy, color: PlateColor(hex: "#982425")!, ice: .block,
    garnish: [.wheelOrange])
  var request: PlateRequest {
    PlateRequest(spec: spec, style: .engraved, layout: .card, pixelWidth: 384)
  }

  @Test func memoryHitAfterLoad() async throws {
    let cache = PlateCache(directory: nil)
    #expect(cache.cachedImage(request) == nil)
    let first = try #require(await cache.image(request))
    #expect(cache.cachedImage(request) === first)
    #expect(await cache.image(request) === first)
  }

  @Test func concurrentRequestsShareOneRender() async throws {
    let cache = PlateCache(directory: nil)
    let request = request
    let images = await withTaskGroup(of: CGImage?.self) { group in
      for _ in 0..<8 { group.addTask { await cache.image(request) } }
      return await group.reduce(into: []) { $0.append($1) }
    }
    let first = try #require(images.first ?? nil)
    #expect(images.allSatisfy { $0 === first })
  }

  @Test func diskSurvivesANewCache() async throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(
      "plates-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: dir) }
    _ = try #require(await PlateCache(directory: dir).image(request))
    let files = try FileManager.default.contentsOfDirectory(
      at: dir.appendingPathComponent("v\(PlateRenderer.version)"), includingPropertiesForKeys: nil)
    #expect(files.count == 1 && files[0].pathExtension == "jpg")
    let image = try #require(PlateCache(directory: dir).imageNow(request))
    #expect(image.width == 384 && image.height == 512)
  }

  @Test func otherVersionsAreDeleted() async throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(
      "plates-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: dir) }
    let stale = dir.appendingPathComponent("v0")
    try FileManager.default.createDirectory(at: stale, withIntermediateDirectories: true)
    _ = PlateCache(directory: dir).imageNow(request)
    #expect(!FileManager.default.fileExists(atPath: stale.path))
  }

  @Test func widthsSnapToBuckets() {
    #expect(PlateRequest.bucketedWidth(100) == 384)
    #expect(PlateRequest.bucketedWidth(570) == 768)
    #expect(PlateRequest.bucketedWidth(1110) == 1152)
    #expect(PlateRequest.bucketedWidth(5000) == 1536)
  }
}
