import Foundation
import JavaScriptCore
import RecipeKit
import Testing

/// The original JS renderer (`Reference/cocktail-plates.js`) running in JavaScriptCore: the
/// oracle the Swift port is checked against.
final class ReferenceRenderer {
  private let ctx: JSContext
  private let api: JSValue

  init() throws {
    let url = try #require(
      Bundle.module.url(
        forResource: "cocktail-plates", withExtension: "js", subdirectory: "Reference"))
    let original = try String(contentsOf: url, encoding: .utf8)
    // Deliberate departures from the original, applied to it so parity still holds:
    // liquid volumes start from the outer edge of a flat floor (`liquidPoly` in SharedDrawing).
    let floorEdge = (
      "const pr = innerBetween(G, y0, y1, 0);",
      """
      let pr = innerBetween(G, y0, y1, 0).filter(p => p[0] > 0);
        let edge = -1; pr.forEach((p, i) => { if (p[1] <= pr[0][1] + 1e-9) edge = i; });
        if (edge > 0) pr = pr.slice(edge);
      """
    )
    #expect(original.contains(floorEdge.0), "the reference changed; update the patch")
    let source = original.replacingOccurrences(of: floorEdge.0, with: floorEdge.1)
    ctx = JSContext()!
    var failure: String?
    ctx.exceptionHandler = { _, e in failure = e?.toString() }
    ctx.evaluateScript("var self = this;")
    ctx.evaluateScript(source)
    if let failure { throw ReferenceError(message: failure) }
    api = ctx.objectForKeyedSubscript("CocktailPlates")
  }

  struct ReferenceError: Error {
    var message: String
  }

  /// `specFromRecipe(recipe, index)` as a JSON object.
  func spec(_ recipe: Any, index: Int) -> [String: Any] {
    api.invokeMethod("specFromRecipe", withArguments: [recipe, index]).toDictionary()
      as? [String: Any] ?? [:]
  }

  /// `render(specFromRecipe(recipe, index), { style, id })`.
  func svg(_ recipe: Any, index: Int, style: String, id: String) -> String {
    let spec = api.invokeMethod("specFromRecipe", withArguments: [recipe, index])!
    let opts = JSValue(object: ["style": style, "id": id], in: ctx)!
    return api.invokeMethod("render", withArguments: [spec, opts]).toString()
  }
}

/// Seed recipes as raw JSON (for the JS) and decoded (for Swift), in the same order.
enum Seeds {
  static func all() throws -> [(json: Any, recipe: Recipe)] {
    var out: [(Any, Recipe)] = []
    for seed in [BundledSeed.iba, .common] {
      let data = try Data(contentsOf: try SeedCatalog.bundledURL(seed))
      let raw = try #require(
        (try JSONSerialization.jsonObject(with: data) as? [String: Any])?["recipes"] as? [Any])
      let decoded = try SeedCatalog.decode(data).recipes
      #expect(raw.count == decoded.count)
      out += zip(raw, decoded).map { ($0, $1) }
    }
    return out
  }
}
