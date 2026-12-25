import Foundation
import RecipeKit

extension Bundle {
  /// Where the words of a recipe (units, methods, glasses, ice, tastes) are looked up: the app's
  /// own strings, in its language; or another language's while `RecipeTranslations.rendering`
  /// renders in it, as the website's export does for its French pages (`SiteCocktailsTests`).
  static var recipeWords: Bundle {
    guard let rendering = RecipeTranslations.rendering,
      let path = Bundle.main.path(forResource: rendering.language, ofType: "lproj"),
      let bundle = Bundle(path: path)
    else { return .main }
    return bundle
  }
}
