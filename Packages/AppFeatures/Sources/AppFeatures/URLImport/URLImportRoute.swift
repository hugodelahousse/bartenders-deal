import Foundation
import ShareInboxKit
import SwiftUI

#if DEBUG || AUTOMATION
/// Link imports for `Routes`: a made-up page read by the real importer, no network.
@MainActor enum URLImportRoute {
  static let link = "https://example.com/recipes/gold-rush"

  static let blocked = RecipeEditorView.DescribeStart(
    text: link,
    problem: RecipeURLImporter.ImportError.blocked(host: "example.com").errorDescription)

  private static let page = """
    <title>Gold Rush Cocktail Recipe | Example</title>
    <script type="application/ld+json">{"@type": "Recipe", "name": "Gold Rush Cocktail Recipe",
    "recipeIngredient": ["2 oz bourbon", "\u{be} oz lemon juice", "\u{be} oz honey syrup",
    "Lemon peel, for garnish"],
    "recipeInstructions": ["Shake the bourbon, lemon juice and honey syrup with ice.",
    "Strain over a large ice cube.", "Garnish with lemon peel."]}</script>
    """

  /// `editor/link/draft`: the page read into the editor, its guesses highlighted.
  static func draft() -> RecipeDraft {
    let importer = RecipeURLImporter(parser: .heuristicOnly())
    guard let url = URL(string: link), let page = importer.read(html: page, url: url) else {
      return .new(id: "user.link")
    }
    return RecipeDraft(imported: page, id: "user.link")
  }
}

/// The share extension's screen for `Routes`.
struct ShareExtensionRoute: View {
  let state: ShareExtensionModel.State
  var body: some View { ShareExtensionView(model: ShareExtensionModel(state: state)) {} }
}
#endif
