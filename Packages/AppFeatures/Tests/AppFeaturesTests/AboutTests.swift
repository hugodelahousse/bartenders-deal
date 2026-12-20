import Foundation
import Testing

@testable import AppFeatures

/// About's links (#183): the share service's pages, so they move with `ShareLinks.baseURL`.
struct AboutTests {
  @Test func linksAreTheShareServicesPages() {
    let base = ShareLinks.baseURL.absoluteString
    #expect(About.privacyURL.absoluteString == base + "/privacy")
    #expect(About.supportURL.absoluteString == base + "/support")
    #expect(About.termsURL.absoluteString == base + "/terms")
  }

  @Test func creditsEveryBundledFont() throws {
    // Every OFL font CocktailPlates bundles has a line in Acknowledgements.
    let fonts = URL(filePath: #filePath)
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
      .appending(path: "../CocktailPlates/Sources/CocktailPlates/Resources/Fonts")
    let licenses = try FileManager.default.contentsOfDirectory(atPath: fonts.path)
      .filter { $0.hasPrefix("OFL-") }
    #expect(licenses.count == About.fonts.count)
    for font in About.fonts {
      let file = "OFL-" + font.name.lowercased().replacing(" ", with: "") + ".txt"
      #expect(licenses.contains(file), "\(font.name): no \(file)")
    }
  }
}
