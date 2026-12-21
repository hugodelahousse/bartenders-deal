import Foundation

/// What a web page says about its recipe, as written: the name, ingredient lines and steps,
/// before any reading of amounts or matching to the catalog (#205). `read(_:)` tries, in order:
/// schema.org `Recipe` in JSON-LD, then in microdata or RDFa, then the page's visible text (an
/// ingredient-looking list and the method after it). `WebRecipeReader` turns it into a draft.
struct WebRecipe: Equatable, Sendable {
  enum Source: String, Equatable, Sendable {
    /// `<script type="application/ld+json">`
    case jsonLD
    /// `itemprop` or RDFa `property` attributes
    case microdata
    /// No structured data: read from the visible text.
    case page
  }

  var name: String
  var ingredients: [String]
  var steps: [String]
  var source: Source
  /// "Makes 2", "1 drink": the servings the amounts are for, as written.
  var yield: String?

  /// Reads the recipe from a page, structured data first. `nil` when nothing on it looks like a
  /// recipe.
  static func read(_ document: HTMLDocument) -> WebRecipe? {
    let fallbackName = pageName(document)
    if var recipe = fromJSONLD(document.jsonLD) ?? fromMicrodata(document) {
      if recipe.name.isEmpty { recipe.name = fallbackName }
      // Some plugins leave the method out of the structured data; the page still has it.
      if recipe.steps.isEmpty, let page = fromPage(document, name: fallbackName) {
        recipe.steps = page.steps
      }
      return recipe
    }
    return fromPage(document, name: fallbackName)
  }

  // MARK: JSON-LD

  static func fromJSONLD(_ scripts: [String]) -> WebRecipe? {
    var best: WebRecipe?
    for script in scripts {
      guard let json = parseJSON(script) else { continue }
      for object in recipes(in: json) {
        let recipe = WebRecipe(
          name: plain(object["name"] ?? object["headline"]),
          ingredients: strings(object["recipeIngredient"] ?? object["ingredients"]),
          steps: steps(object["recipeInstructions"]),
          source: .jsonLD,
          yield: strings(object["recipeYield"] ?? object["yield"]).last)
        guard !recipe.ingredients.isEmpty else { continue }
        if recipe.ingredients.count > best?.ingredients.count ?? 0 { best = recipe }
      }
    }
    return best
  }

  /// Lenient: some sites leave raw newlines or tabs inside strings, or wrap the JSON in a comment.
  private static func parseJSON(_ text: String) -> Any? {
    var text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    for (open, close) in [("<!--", "-->"), ("<![CDATA[", "]]>"), ("//<![CDATA[", "//]]>")]
    where text.hasPrefix(open) && text.hasSuffix(close) {
      text = String(text.dropFirst(open.count).dropLast(close.count))
    }
    if let data = text.data(using: .utf8),
      let json = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    {
      return json
    }
    let cleaned = text.replacingOccurrences(of: "\n", with: " ")
      .replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\t", with: " ")
    return cleaned.data(using: .utf8).flatMap {
      try? JSONSerialization.jsonObject(with: $0, options: [.fragmentsAllowed])
    }
  }

  /// Every object typed `Recipe`, wherever it sits: top level, an array, `@graph`, or nested
  /// under `mainEntity`.
  private static func recipes(in json: Any) -> [[String: Any]] {
    if let array = json as? [Any] { return array.flatMap(recipes) }
    guard let object = json as? [String: Any] else { return [] }
    if isType(object["@type"], "Recipe") { return [object] }
    return object.values.flatMap { value -> [[String: Any]] in
      value is [Any] || value is [String: Any] ? recipes(in: value) : []
    }
  }

  private static func isType(_ value: Any?, _ type: String) -> Bool {
    let types =
      (value as? [Any])?.compactMap { $0 as? String } ?? [value as? String].compactMap { $0 }
    return types.contains { $0 == type || $0.hasSuffix("/" + type) || $0.hasSuffix(":" + type) }
  }

  /// A string, a list of strings, or objects carrying one (`{"ingredient": "2 oz. white rum"}`).
  private static func strings(_ value: Any?) -> [String] {
    switch value {
    case let string as String:
      return [plain(string)].filter { !$0.isEmpty }
    case let number as NSNumber:
      return [number.stringValue]
    case let array as [Any]:
      return array.flatMap(strings)
    case let object as [String: Any]:
      for key in ["text", "ingredient", "name", "value", "@value"] {
        if let found = object[key], !(found is NSNull) { return strings(found) }
      }
      return []
    default:
      return []
    }
  }

  /// `recipeInstructions`: one text, a list of texts, `HowToStep`s, or `HowToSection`s of them.
  private static func steps(_ value: Any?) -> [String] {
    switch value {
    case let string as String:
      return lines(inMarkup: string)
    case let array as [Any]:
      return array.flatMap(steps)
    case let object as [String: Any]:
      if let items = object["itemListElement"] { return steps(items) }
      if let text = object["text"] as? String { return lines(inMarkup: text) }
      if let name = object["name"] as? String { return lines(inMarkup: name) }
      return []
    default:
      return []
    }
  }

  /// Plain text from a value that may hold markup or entities.
  private static func plain(_ value: Any?) -> String {
    guard let string = value as? String else { return "" }
    if string.contains("<") { return HTMLDocument("<p>\(string)</p>").root.text }
    return HTMLDocument.collapse(HTMLDocument.decodeEntities(string))
  }

  /// A method written as one text: its paragraphs, list items or lines.
  private static func lines(inMarkup text: String) -> [String] {
    let blocks: [String]
    if text.contains("<") {
      blocks = HTMLDocument("<div>\(text)</div>").blocks().map(\.text)
    } else {
      blocks = HTMLDocument.decodeEntities(text).components(separatedBy: .newlines)
    }
    return blocks.map(HTMLDocument.collapse).filter { !$0.isEmpty }
  }

  // MARK: Microdata and RDFa

  static func fromMicrodata(_ document: HTMLDocument) -> WebRecipe? {
    guard
      let scope = document.root.descendants(where: {
        isType($0["itemtype"].map { $0.trimmingCharacters(in: .whitespaces) }, "Recipe")
          || ($0["typeof"] ?? "").split(separator: " ").contains { isType(String($0), "Recipe") }
      }).first
    else { return nil }
    let ingredients = properties(["recipeIngredient", "ingredients"], in: scope).map(value)
      .filter { !$0.isEmpty }
    guard !ingredients.isEmpty else { return nil }
    let steps = properties(["recipeInstructions"], in: scope).flatMap { element -> [String] in
      if let content = element["content"] { return lines(inMarkup: content) }
      let blocks = HTMLDocument.blocks(of: element).map(\.text)
      return blocks.isEmpty ? [element.text] : blocks
    }.filter { !$0.isEmpty }
    return WebRecipe(
      name: properties(["name"], in: scope).first.map(value) ?? "",
      ingredients: ingredients, steps: steps, source: .microdata,
      yield: properties(["recipeYield"], in: scope).first.map(value))
  }

  /// Elements of `scope` with one of these `itemprop`s (or `property="schema:…"`), skipping
  /// nested items (the author's name isn't the recipe's).
  private static func properties(_ names: Set<String>, in scope: HTMLDocument.Element)
    -> [HTMLDocument.Element]
  {
    var found: [HTMLDocument.Element] = []
    func walk(_ element: HTMLDocument.Element) {
      for case .element(let child) in element.children {
        let props = ((child["itemprop"] ?? "") + " " + (child["property"] ?? ""))
          .split(separator: " ").map { $0.split(separator: ":").last.map(String.init) ?? "" }
        if props.contains(where: names.contains) { found.append(child) }
        let nested = child["itemscope"] != nil || child["typeof"] != nil
        if !nested { walk(child) }
      }
    }
    walk(scope)
    return found
  }

  private static func value(_ element: HTMLDocument.Element) -> String {
    HTMLDocument.collapse(element["content"] ?? element.text)
  }

  // MARK: The page's own text

  /// No structured data: the longest run of ingredient-looking lines (a list or table, ideally
  /// under an "Ingredients" heading), then the method that follows it.
  static func fromPage(_ document: HTMLDocument, name: String) -> WebRecipe? {
    let blocks = document.blocks()
    guard let run = PageReader.ingredientRun(in: blocks) else { return nil }
    let ingredients = run.indices.map { blocks[$0].text }
    let steps = PageReader.method(in: blocks, after: run.upperBound)
    return WebRecipe(
      name: name.isEmpty ? PageReader.title(in: blocks, before: run.lowerBound) ?? "" : name,
      ingredients: ingredients, steps: steps, source: .page,
      yield: PageReader.yield(in: blocks, before: run.lowerBound))
  }

  /// The recipe's name from the page: its Open Graph title, first heading or `<title>`, unless
  /// that's the site's boilerplate ("Recipe Detail Page | LCBO"). Empty when none is usable.
  static func pageName(_ document: HTMLDocument) -> String {
    let headings = document.root.descendants { $0.name == "h1" }.map(\.text)
    let candidates = [document.meta("og:title")] + headings + [document.title]
    return candidates.compactMap { $0 }.first { !$0.isEmpty && !isBoilerplate($0) } ?? ""
  }

  static func isBoilerplate(_ title: String) -> Bool {
    let lower = title.lowercased()
    return ["detail page", "page not found", "404", "home page", "search results", "log in"]
      .contains { lower.contains($0) }
  }
}
