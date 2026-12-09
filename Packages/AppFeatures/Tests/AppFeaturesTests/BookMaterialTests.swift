import Testing
import UIKit

@testable import AppFeatures

@Suite struct BookMaterialTests {
  @Test(arguments: BookMaterial.allCases)
  func loadsFromBundleAtTripleScale(_ material: BookMaterial) throws {
    let image = try #require(material.image)
    #expect(image.scale == 3)
    let expected: UIEdgeInsets =
      switch material {
      case .pagePaper: .init(top: 16, left: 16, bottom: 16, right: 16)
      case .foreEdge: .init(top: 4, left: 16, bottom: 4, right: 16)
      default: .zero
      }
    #expect(image.capInsets == expected)
  }
}
