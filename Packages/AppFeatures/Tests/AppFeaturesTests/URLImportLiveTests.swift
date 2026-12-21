import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// Imports real pages over the network, only when `tools/url-import/smoke` asks for it.
@MainActor
@Suite struct URLImportLiveTests {
  @Test(.enabled(if: !liveImportURLs.isEmpty)) func livePages() async {
    var read = 0
    for url in liveImportURLs {
      let importer = RecipeURLImporter(
        parser: .heuristicOnly(), knownNames: Fixtures.library.recipes.map(\.name))
      do {
        let page = try await importer.importRecipe(from: url)
        let recipe = page.recipe
        read += 1
        print("LIVE ok   \(url.absoluteString)")
        print("LIVE        \(page.source?.rawValue ?? "model") · \(recipe.name)")
        for line in recipe.ingredients {
          print("LIVE        \(URLImportTests.describe(line.amount)) \(line.name)")
        }
        print(
          "LIVE        garnish: \(recipe.garnishes.map(\.name).joined(separator: ", ")) · steps: \(recipe.steps.count)\(recipe.uncertain.contains(.steps) ? " (made up)" : "")"
        )
      } catch {
        print("LIVE FAIL \(url.absoluteString)")
        print("LIVE        \(error.localizedDescription)")
      }
    }
    print("LIVE \(read)/\(liveImportURLs.count) pages imported")
  }
}

private let liveImportURLs =
  (ProcessInfo.processInfo.environment["BD_URL_IMPORT_LIVE"] ?? "")
  .split(separator: " ").compactMap { URL(string: String($0)) }
