import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// French recipe pages (#247), read through the same path as English ones. Inline pages: no saved
/// French page is in the corpus yet.
@MainActor
struct FrenchURLImportTests {
  let reader = WebRecipeReader(
    assembler: RecipeDraftParser.heuristicOnly().assembler,
    knownNames: Fixtures.library.recipes.map(\.name))

  @Test func aPageWithoutStructuredData() throws {
    let html = """
      <html><head><title>Recette du Mojito - Le Bar</title></head><body>
      <h1>Recette du Mojito</h1>
      <p>Pour 1 personne</p>
      <h2>Ingrédients</h2>
      <ul>
      <li>6 feuilles de menthe</li>
      <li>4,5 cl de rhum blanc</li>
      <li>2,5 cl de jus de citron vert</li>
      <li>2 cuillères de bar de sucre</li>
      <li>Eau gazeuse pour compléter</li>
      <li>Glace pilée</li>
      <li>1 brin de menthe pour décorer</li>
      </ul>
      <h2>Préparation</h2>
      <ol>
      <li>Piler délicatement la menthe avec le sucre et le jus de citron vert.</li>
      <li>Ajouter le rhum et remplir le verre de glace pilée.</li>
      <li>Compléter d'eau gazeuse.</li>
      <li>Décorer d'un brin de menthe.</li>
      </ol>
      </body></html>
      """
    let web = try #require(WebRecipe.read(HTMLDocument(html)))
    #expect(web.source == .page)
    #expect(web.ingredients.first == "6 feuilles de menthe")
    #expect(web.steps.count == 4)

    let parsed = reader.parsed(web)
    #expect(parsed.name == "Mojito")
    #expect(
      parsed.ingredients.map(\.name) == ["Mint", "White rum", "Lime juice", "Sugar", "Soda water"])
    #expect(parsed.ingredients[1].amount == .ml(45))
    #expect(parsed.ingredients[2].amount == .ml(25))
    #expect(parsed.ingredients[4].amount == .approximate(.topUp))
    #expect(parsed.garnishes.map(\.name) == ["Mint sprig"])
    #expect(parsed.technique == .muddle)
    #expect(parsed.ice == .crushed)
    #expect(parsed.steps.first?.hasPrefix("Piler") == true)
  }

  @Test func jsonLDInFrench() throws {
    let html = """
      <html><head><script type="application/ld+json">
      {"@context":"https://schema.org","@type":"Recipe","name":"Le Negroni : la vraie recette",
      "recipeYield":"1","recipeIngredient":["3 cl de gin","3 cl de Campari",
      "3 cl de vermouth rouge","1 rondelle d'orange (pour décorer)"],
      "recipeInstructions":[{"@type":"HowToStep","text":"Remuer au verre à mélange avec de la glace."},
      {"@type":"HowToStep","text":"Filtrer dans un verre old fashioned sur un gros glaçon."}]}
      </script></head><body></body></html>
      """
    let web = try #require(WebRecipe.read(HTMLDocument(html)))
    let parsed = reader.parsed(web)
    #expect(parsed.name == "Negroni")
    #expect(parsed.ingredients.map(\.name) == ["Gin", "Campari", "Sweet vermouth"])
    #expect(parsed.garnishes.map(\.name) == ["Orange slice"])
    #expect(parsed.technique == .stir)
    #expect(parsed.glass == .rocks)
    #expect(parsed.ice == .cubes)
  }

  @Test func frenchWebLines() {
    #expect(WebLine.classify("Glaçons") == .ice)
    #expect(WebLine.classify("Glace pilée pour servir") == .ice)
    #expect(WebLine.classify("1 zeste d'orange pour décorer") == .garnish("zeste d'orange"))
    #expect(WebLine.normalized("Le jus d'un citron vert").hasPrefix("30 ml jus de citron vert"))
    #expect(WebLine.isEstimate("Le jus d'un citron vert"))
    #expect(WebLine.garnish(inStep: "Décorer d'un zeste d'orange.") == "zeste d'orange")
    #expect(PageReader.isIngredientLine("4,5 cl de gin"))
    #expect(!PageReader.isIngredientLine("Verser 4,5 cl de gin dans le verre"))
  }

  @Test func frenchTitles() {
    let matcher = IngredientMatcher(catalog: Fixtures.catalog)
    let known = Fixtures.library.recipes.map(\.name)
    func name(_ title: String) -> String {
      WebLine.drinkName(title, known: known, matcher: matcher)
    }
    #expect(name("Recette du Mojito") == "Mojito")
    #expect(name("La recette du cocktail Daiquiri") == "Daiquiri")
    #expect(name("Negroni : la recette") == "Negroni")
  }
}
