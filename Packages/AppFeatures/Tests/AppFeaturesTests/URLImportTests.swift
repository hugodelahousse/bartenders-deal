import Foundation
import RecipeKit
import ShareInboxKit
import Testing

@testable import AppFeatures

/// The URL import corpus (#205): real pages from cocktail sites, saved in `URLImport/` with their
/// source and fetch date (`tools/url-import/corpus.tsv`; re-check them live with
/// `tools/url-import/smoke`). Each page must import with the right name, ingredients and amounts,
/// or, for sites that refuse apps, fail with a message that says so. No network here.
@MainActor
@Suite struct URLImportTests {
  /// A fixture and what it must import as.
  struct Expected: Sendable, CustomTestStringConvertible {
    var fixture: String
    var source: WebRecipe.Source?
    /// Folded, the imported name must contain this.
    var name: String = ""
    /// Each ingredient in order: words its name must contain, and its amount in ml (or a count,
    /// or nil for no amount).
    var ingredients: [(String, Double?)] = []
    var garnish: String?
    /// The import must fail with this.
    var error: RecipeURLImporter.ImportError?

    var testDescription: String { fixture }
  }

  nonisolated static let corpus: [Expected] = [
    .init(
      fixture: "tastingtable", source: .jsonLD, name: "negroni",
      ingredients: [("gin", 30), ("vermouth", 30), ("campari", 30)], garnish: "orange"),
    .init(
      fixture: "imbibe", source: .jsonLD, name: "daiquiri",
      ingredients: [("rum", 60), ("lime juice", 30), ("syrup", 15)]),
    .init(
      fixture: "bbcgoodfood", source: .jsonLD, name: "mojito",
      ingredients: [("lime juice", 30), ("sugar", 1), ("mint", nil), ("rum", 60), ("soda", nil)],
      garnish: "sprig"),
    .init(
      fixture: "chowhound", source: .jsonLD, name: "paper plane",
      ingredients: [("bourbon", 22.5), ("aperol", 22.5), ("nonino", 22.5), ("lemon juice", 22.5)]),
    .init(
      fixture: "recipetineats", source: .jsonLD, name: "mojito",
      ingredients: [("lime juice", 30), ("syrup", 30), ("mint", 10), ("rum", 60), ("soda", 125)],
      garnish: "lime"),
    .init(
      fixture: "jamieoliver", source: .jsonLD, name: "mojito",
      ingredients: [("bacardi", 60), ("lime", 0.5), ("mint", 12), ("sugar", 2), ("soda", 1)],
      garnish: "mint"),
    .init(
      fixture: "americastestkitchen", source: .jsonLD, name: "negroni",
      ingredients: [("gin", 30), ("campari", 30), ("vermouth", 30)], garnish: "orange"),
    .init(
      fixture: "vinepair", source: .jsonLD, name: "negroni",
      ingredients: [("gin", 30), ("vermouth", 30), ("campari", 30)], garnish: "orange"),
    .init(
      fixture: "loveandlemons", source: .jsonLD, name: "margarita",
      ingredients: [("tequila", 30), ("triple sec", 30), ("lime juice", 30), ("syrup", 15)],
      garnish: "lime"),
    .init(
      fixture: "onceuponachef", source: .jsonLD, name: "margarita",
      ingredients: [("tequila", 60), ("triple sec", 30), ("lime juice", 30), ("syrup", 7.5)],
      garnish: "lime"),
    .init(
      fixture: "punch", source: .microdata, name: "negroni",
      ingredients: [("gin", 30), ("campari", 30), ("vermouth", 30)], garnish: "peel"),
    .init(
      fixture: "kindred", source: .microdata, name: "last word",
      ingredients: [("gin", 22.5), ("maraschino", 22.5), ("chartreuse", 22.5), ("lime", 22.5)]),
    .init(
      fixture: "diffords", source: .page, name: "negroni",
      ingredients: [("gin", 30), ("bitter", 30), ("vermouth", 30)]),
    .init(
      fixture: "iba", source: .page, name: "negroni",
      ingredients: [("gin", 30), ("campari", 30), ("vermouth", 30)], garnish: "orange"),
    .init(
      fixture: "substack", source: .page, name: "daiquiri",
      ingredients: [("rum", 50), ("lime juice", 15), ("syrup", 10)]),
    .init(
      fixture: "tuxedono2", source: .page, name: "margarita",
      ingredients: [("tequila", 60), ("lime juice", 22.5), ("orange liqueur", 22.5)],
      garnish: "lime"),
    .init(
      // Written for two: the amounts are halved.
      fixture: "smittenkitchen", source: .microdata, name: "margarita",
      ingredients: [
        ("salt", 0.5), ("tajin", 0.5), ("tequila", 67.5), ("cointreau", 45), ("lime juice", 45),
      ]),
    .init(
      fixture: "lcbo", source: .page, name: "paper plane",
      ingredients: [("nonino", 22.5), ("bourbon", 22.5), ("aperol", 22.5), ("lemon juice", 22.5)]),
    .init(
      fixture: "themanual", source: .page, name: "margarita",
      ingredients: [("tequila", 60), ("lime juice", 30), ("sweetener", 30)]),
    .init(
      fixture: "bcliquorstores", source: .page, name: "mojito",
      ingredients: [("mint", 20), ("lime", 1), ("sugar", nil), ("rum", 120), ("soda", 250)],
      garnish: "lime"),
    .init(fixture: "liquor", error: .blocked(host: "liquor.com")),
    .init(fixture: "cookieandkate", error: .blocked(host: "cookieandkate.com")),
  ]

  // MARK: Corpus

  @Test(arguments: corpus)
  func page(_ expected: Expected) async throws {
    let result = await Self.run(expected)
    #expect(
      result.problems.isEmpty, "\(expected.fixture): \(result.problems.joined(separator: "; "))")
  }

  /// ≥ 90% of the pages import with the right name, ingredients and amounts (the issue's bar),
  /// and the table for the PR.
  @Test func corpusReport() async throws {
    var rows = [
      "| Page | Read from | Name | Ingredients + amounts | Steps |", "|---|---|---|---|---|",
    ]
    var passed = 0
    for expected in Self.corpus {
      let result = await Self.run(expected)
      if result.problems.isEmpty { passed += 1 }
      rows.append(result.row)
    }
    let report = rows.joined(separator: "\n")
    print("URL import corpus: \(passed)/\(Self.corpus.count)\n\(report)")
    #expect(Double(passed) / Double(Self.corpus.count) >= 0.9)
  }

  struct Outcome {
    var problems: [String] = []
    var row = ""
  }

  static func run(_ expected: Expected) async -> Outcome {
    var outcome = Outcome()
    let (html, url, status) = fixture(expected.fixture)
    let importer = RecipeURLImporter(
      parser: .heuristicOnly(), knownNames: Fixtures.library.recipes.map(\.name)
    ) { request in
      let response = HTTPURLResponse(
        url: request.url!, statusCode: status, httpVersion: nil,
        headerFields: ["Content-Type": "text/html; charset=utf-8"])!
      return (Data(html.utf8), response)
    }
    let host = RecipeURLImporter.displayHost(url)
    do {
      let imported = try await importer.importRecipe(from: url)
      let recipe = imported.recipe
      if let error = expected.error {
        outcome.problems.append("expected \(error), got a recipe")
      }
      if imported.source != expected.source {
        outcome.problems.append("read from \(String(describing: imported.source))")
      }
      let nameOK = IngredientMatcher.fold(recipe.name).contains(expected.name)
      if !nameOK { outcome.problems.append("name \"\(recipe.name)\"") }
      var ingredientsOK = recipe.ingredients.count == expected.ingredients.count
      if !ingredientsOK {
        outcome.problems.append(
          "\(recipe.ingredients.count) ingredients: "
            + recipe.ingredients.map { "\(describe($0.amount)) \($0.name)" }.joined(separator: ", ")
        )
      }
      for (ingredient, (words, amount)) in zip(recipe.ingredients, expected.ingredients) {
        let name = IngredientMatcher.fold(ingredient.name + " " + (ingredient.note ?? ""))
        let value = quantity(ingredient.amount)
        let amountOK =
          amount.map { want in value.map { abs($0 - want) < 0.6 } ?? false } ?? (value == nil)
        if !name.contains(words) || !amountOK {
          ingredientsOK = false
          outcome.problems.append("\(words): got \(describe(ingredient.amount)) \(ingredient.name)")
        }
      }
      if let garnish = expected.garnish,
        !recipe.garnishes.contains(where: { IngredientMatcher.fold($0.name).contains(garnish) })
      {
        outcome.problems.append("garnish \(recipe.garnishes.map(\.name))")
      }
      let stepsOK = !recipe.uncertain.contains(.steps)
      if !stepsOK { outcome.problems.append("no steps") }
      outcome.row =
        "| \(host) | \(imported.source.map(label) ?? "model") | \(nameOK ? "✓" : "✗") \(recipe.name) "
        + "| \(ingredientsOK ? "✓" : "✗") \(recipe.ingredients.count) "
        + "| \(stepsOK ? "✓ \(recipe.steps.count)" : "✗") |"
    } catch {
      let message = (error as? RecipeURLImporter.ImportError).map { "\($0)" } ?? "\(error)"
      if let want = expected.error, (error as? RecipeURLImporter.ImportError) == want {
        outcome.row = "| \(host) | refused (\(status)) | says so | — | — |"
      } else {
        outcome.problems.append("failed: \(message)")
        outcome.row = "| \(host) | ✗ \(message) | | | |"
      }
    }
    return outcome
  }

  private static func label(_ source: WebRecipe.Source) -> String {
    switch source {
    case .jsonLD: "JSON-LD"
    case .microdata: "microdata/RDFa"
    case .page: "page text"
    }
  }

  /// ml for poured volumes, the count or number of spoons otherwise.
  private static func quantity(_ amount: Amount?) -> Double? {
    guard case .measured(let measure)? = amount else { return nil }
    if measure.unit == .ml || measure.unit == .oz { return measure.converted(to: .ml)?.value }
    return measure.value
  }

  static func describe(_ amount: Amount?) -> String {
    switch amount {
    case .measured(let measure)?: "\(RecipeFormatting.number(measure.value)) \(measure.unit)"
    case .approximate(let approx, _)?: "\(approx)"
    case nil: "–"
    }
  }

  /// The saved page, its source URL and the status it was served with.
  static func fixture(_ name: String) -> (String, URL, Int) {
    let file = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "URLImport").appending(path: "\(name).html")
    let html = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
    func header(_ key: String) -> String? {
      guard let range = html.range(of: #"\#(key): (\S+)"#, options: .regularExpression) else {
        return nil
      }
      return String(html[range].dropFirst(key.count + 2))
    }
    let url = header("source").flatMap(URL.init(string:)) ?? URL(string: "https://example.com")!
    return (html, url, header("status").flatMap(Int.init) ?? 200)
  }

  // MARK: Into the editor

  @Test func draftKeepsTheSourceAndItsGuesses() throws {
    let (html, url, _) = Self.fixture("vinepair")
    let page = try #require(RecipeURLImporter(parser: .heuristicOnly()).read(html: html, url: url))
    let draft = RecipeDraft(imported: page, id: "user.x")
    #expect(draft.canSave)
    #expect(draft.uncertain.contains(.ice) == page.recipe.uncertain.contains(.ice))
    #expect(draft.recipe().sourceURL == url)
    #expect(draft.recipe().image == nil)
    // Editing a saved import keeps its credit.
    #expect(RecipeDraft.edit(draft.recipe()).recipe().sourceURL == url)
  }

  // MARK: Shared from Safari

  @Test func inboxKeepsPagesInOrderUntilRemoved() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    let inbox = ShareInbox(folder: folder)
    #expect(inbox.next() == nil)
    let first = SharedPage(url: URL(string: "https://a.com/1")!, html: "<p>1</p>")
    let second = SharedPage(url: URL(string: "https://a.com/2")!)
    try inbox.add(second, now: Date(timeIntervalSince1970: 2000))
    try inbox.add(first, now: Date(timeIntervalSince1970: 1000))
    let item = try #require(inbox.next())
    #expect(item.page == first)
    #expect(inbox.next()?.page == first)
    inbox.remove(item)
    #expect(inbox.next()?.page == second)
  }

  /// Safari's copy is read as it is, with no request; a bare link is fetched.
  @Test func sharedPages() async throws {
    let (html, url, _) = Self.fixture("vinepair")
    let offline = RecipeURLImporter(parser: .heuristicOnly()) { _ in throw URLError(.badURL) }
    let imported = try await offline.importRecipe(from: SharedPage(url: url, html: html))
    #expect(imported.recipe.ingredients.count == 3)
    await #expect(throws: RecipeURLImporter.ImportError.unreachable) {
      try await offline.importRecipe(from: SharedPage(url: url))
    }
  }

  // MARK: Pieces

  @Test func linksInPastedText() {
    #expect(RecipeURLImporter.link(in: " https://punchdrink.com/recipes/negroni/ \n") != nil)
    #expect(RecipeURLImporter.link(in: "punchdrink.com/recipes/negroni")?.scheme == "https")
    #expect(RecipeURLImporter.link(in: "2 oz gin, 1 oz Campari") == nil)
    #expect(RecipeURLImporter.link(in: "Negroni.") == nil)
    #expect(RecipeURLImporter.link(in: "file:///etc/hosts") == nil)
  }

  @Test func webLines() {
    #expect(WebLine.normalized("1-ounce gin") == "1 ounce gin")
    #expect(WebLine.normalized("30ml / 1 oz  lime juice (, fresh)") == "30ml lime juice (fresh)")
    #expect(
      WebLine.normalized("1/2 cup (125ml)  club soda / soda water")
        == "125 ml club soda / soda water")
    #expect(WebLine.normalized("juice of 1 lime") == "30 ml lime juice (juice of 1 lime)")
    #expect(WebLine.classify("1 orange peel, for garnish") == .garnish("orange peel"))
    #expect(WebLine.classify("Cubed ice") == .ice)
    #expect(WebLine.classify("To Garnish: Sprig of Fresh Mint") == .garnish("Sprig of Fresh Mint"))
    #expect(
      WebLine.cleanStep("POUR all ingredients into ice-filled glass.")
        == "Pour all ingredients into ice-filled glass.")
  }

  @Test func amountsWeCannotMeasureAreNeverGuessed() {
    #expect(WebLine.normalized("1/2 cup club soda") == "120 ml club soda")
    #expect(WebLine.normalized("10g caster sugar") == "caster sugar (10 grams)")
    #expect(LineAmount(WebLine.normalized("10g caster sugar")).amount == nil)
    #expect(WebLine.classify("2 cups (500 ml) ice cubes") == .ice)
    #expect(WebLine.classify("3 slices of cucumber") == .ingredient("3 slices of cucumber"))
  }

  @Test func creditsThePageWithoutTracking() throws {
    let url = try #require(URL(string: "https://a.com/negroni?id=3&utm_source=x&fbclid=y"))
    #expect(RecipeURLImporter.untracked(url).absoluteString == "https://a.com/negroni?id=3")
  }

  @Test func saysWhyAPageFailed() async {
    func failure(_ status: Int, _ type: String, _ body: Data) async -> RecipeURLImporter
      .ImportError?
    {
      let importer = RecipeURLImporter(parser: .heuristicOnly()) { request in
        let response = HTTPURLResponse(
          url: request.url!, statusCode: status, httpVersion: nil,
          headerFields: ["Content-Type": type])!
        return (body, response)
      }
      do {
        _ = try await importer.importRecipe(from: URL(string: "http://www.a.com/x")!)
        return nil
      } catch { return error as? RecipeURLImporter.ImportError }
    }
    let article = Data("<p>Ten bars to visit in 2026.</p>".utf8)
    #expect(await failure(200, "text/html", article) == .noRecipe(host: "a.com"))
    #expect(await failure(403, "text/html", article) == .blocked(host: "a.com"))
    #expect(await failure(404, "text/html", article) == .unreachable)
    #expect(await failure(200, "application/pdf", article) == .notAPage)
    let big = Data(count: RecipeURLImporter.maxBytes + 1)
    #expect(await failure(200, "text/html", big) == .tooLarge)
  }

  @Test func drinkNames() {
    let matcher = IngredientMatcher(catalog: Fixtures.catalog)
    let known = Fixtures.library.recipes.map(\.name)
    func name(_ title: String) -> String {
      WebLine.drinkName(title, known: known, matcher: matcher)
    }
    #expect(name("Classic Paper Plane Cocktail Recipe - Chowhound") == "Paper Plane")
    #expect(name("Negroni | America's Test Kitchen") == "Negroni")
    #expect(name("Mojito recipe") == "Mojito")
    #expect(
      name("The Paper Plane: an Uncomplicated Cocktail to Add to Your Arsenal") == "Paper Plane")
    #expect(
      name("Our margarita recipe is the only one you’ll ever need, we promise") == "Margarita")
    #expect(name("Champagne Cocktail") == "Champagne Cocktail")
  }

  @Test func readsAJSONLDGraphWithSections() throws {
    let html = """
      <html><head><script type="application/ld+json">
      {"@context":"https://schema.org","@graph":[{"@type":"WebPage"},{"@type":["Recipe"],
      "name":"Gin &amp; Tonic","recipeYield":"1",
      "recipeIngredient":["2 oz gin","4 oz tonic water","Lime wedge, for garnish"],
      "recipeInstructions":[{"@type":"HowToSection","name":"Build","itemListElement":[
      {"@type":"HowToStep","text":"Fill a highball glass with ice."},
      {"@type":"HowToStep","text":"Add the gin, top with tonic and stir gently."}]}]}]}
      </script></head><body></body></html>
      """
    let web = try #require(WebRecipe.read(HTMLDocument(html)))
    #expect(web.name == "Gin & Tonic")
    #expect(web.ingredients.count == 3)
    #expect(
      web.steps == [
        "Fill a highball glass with ice.", "Add the gin, top with tonic and stir gently.",
      ])
  }

  @Test func htmlEntitiesAndImpliedCloses() {
    let document = HTMLDocument(
      "<ul><li>¾ oz lime&nbsp;juice<li>1&frasl;2 oz syrup</ul><p>Shake<p>Strain")
    #expect(
      document.blocks().map(\.text) == ["¾ oz lime juice", "1⁄2 oz syrup", "Shake", "Strain"])
  }
}
