import Testing
import UIKit

@testable import AppFeatures

@Suite struct BookMaterialTests {
  @Test(arguments: BookMaterial.allCases)
  func loadsFromBundleAtTripleScale(_ material: BookMaterial) async throws {
    let textures = await BookTextures.load(
      [.init(material: material, width: 512, height: 512)], scale: 3)
    let image = try #require(textures.images[material])
    #expect(image.scale == 3)
    let expected: UIEdgeInsets =
      switch material {
      case .pagePaper: .init(top: 16, left: 16, bottom: 16, right: 16)
      case .pageBorder: .init(top: 20, left: 20, bottom: 20, right: 20)
      case .foreEdge: .init(top: 4, left: 16, bottom: 4, right: 16)
      default: .zero
      }
    #expect(image.capInsets == expected)
  }

  @MainActor @Test func galleryDecodesWithinTheSwatchBounds() async throws {
    let textures = await BookTextures.load(BookArtGallery.requests, scale: 3)
    for request in BookArtGallery.requests {
      let image = try #require(textures.images[request.material]?.cgImage)
      #expect(image.width <= Int(request.width * 3))
      #expect(image.height <= Int(request.height * 3))
      if request.material == .foreEdge {
        #expect(image.width == 288)
      } else {
        #expect(image.height == 342)
      }
    }
  }
}
