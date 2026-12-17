import Foundation
import RecipeKit
import Testing

@testable import CocktailPlates

/// The Swift port against the original JS (`Reference/cocktail-plates.js`): same spec from every
/// seed recipe, same SVG in both styles.
@Suite struct ParityTests {
  @Test func specsMatchReference() throws {
    let js = try ReferenceRenderer()
    var failures: [String] = []
    for (i, seed) in try Seeds.all().enumerated() {
      let expected = normalize(translate(js.spec(seed.json, index: i)))
      var spec = PlateSpec(recipe: seed.recipe, number: i + 1)
      // The original JS spec predates the native serving details.
      spec.appearance = nil
      let data = try JSONEncoder().encode(spec)
      let actual = normalize(try JSONSerialization.jsonObject(with: data))
      if let d = jsonDiff(expected, actual, path: seed.recipe.id) { failures.append(d) }
    }
    #expect(
      failures.isEmpty,
      "\(failures.count) specs differ:\n\(failures.prefix(20).joined(separator: "\n"))")
  }

  @Test(arguments: [PlateArtStyle.engraved, .riso])
  func svgMatchesReference(style: PlateArtStyle) throws {
    let js = try ReferenceRenderer()
    var failures: [String] = []
    for (i, seed) in try Seeds.all().enumerated() {
      // The JS doesn't escape "&" in the Nick & Nora label.
      let expected = js.svg(seed.json, index: i, style: style.rawValue, id: "cp")
        .replacingOccurrences(of: "NICK & NORA", with: "NICK &amp; NORA")
      // Render the JS spec, so a spec mismatch doesn't show up twice.
      let spec = PlateSpec(recipe: seed.recipe, number: i + 1)
      let actual = SVGWriter.svg(
        PlateRenderer.scene(spec, style: style, layout: .card, id: "cp", garnishLook: .classic))
      if let d = SVGCompare.diff(expected, actual) { failures.append("\(seed.recipe.id): \(d)") }
    }
    #expect(
      failures.isEmpty,
      "\(failures.count) plates differ:\n\(failures.prefix(20).joined(separator: "\n"))")
  }
}

/// The JS spec's field names and shapes, in the Swift spec's: `no` is `number`, gradient stops
/// are `[at, color]` pairs.
private func translate(_ spec: [String: Any]) -> [String: Any] {
  var out = spec
  if let no = out.removeValue(forKey: "no") { out["number"] = no }
  out["opaque"] = nil  // derived from opacity

  if let stops = out["gradient"] as? [[Any]] {
    out["gradient"] = stops.map { ["at": $0[0], "color": $0[1]] }
  }
  return out
}

private func isFalse(_ v: Any) -> Bool {
  guard let n = v as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() else { return false }
  return !n.boolValue
}

/// Drops nulls and `false`, so an omitted optional and an explicit null compare equal.
private func normalize(_ value: Any) -> Any {
  switch value {
  case let d as [String: Any]:
    return d.filter { !($0.value is NSNull) && !isFalse($0.value) }.mapValues(normalize)
  case let a as [Any]:
    return a.map(normalize)
  default:
    return value
  }
}

private func jsonDiff(_ a: Any, _ b: Any, path: String) -> String? {
  switch (a, b) {
  case (let x as [String: Any], let y as [String: Any]):
    for k in Set(x.keys).union(y.keys).sorted() {
      guard let vx = x[k], let vy = y[k] else {
        return "\(path).\(k): only in \(x[k] == nil ? "port" : "reference") = \(x[k] ?? y[k]!)"
      }
      if let d = jsonDiff(vx, vy, path: "\(path).\(k)") { return d }
    }
    return nil
  case (let x as [Any], let y as [Any]):
    if x.count != y.count { return "\(path): \(x) vs \(y)" }
    for (i, (vx, vy)) in zip(x, y).enumerated() {
      if let d = jsonDiff(vx, vy, path: "\(path)[\(i)]") { return d }
    }
    return nil
  case (let x as NSNumber, let y as NSNumber):
    return abs(x.doubleValue - y.doubleValue) < 1e-9 ? nil : "\(path): \(x) vs \(y)"
  case (let x as String, let y as String):
    return x.lowercased() == y.lowercased() ? nil : "\(path): \"\(x)\" vs \"\(y)\""
  default:
    return "\(path): \(a) vs \(b)"
  }
}
