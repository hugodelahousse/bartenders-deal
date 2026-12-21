import Foundation
import RecipeKit
import Testing

@testable import CocktailPlates

/// The website's renderer (`web/plate/plate.wasm`, built from the same files by
/// `scripts/plate-wasm`) against the app's. It runs in Node, like the website's own tests.
@Suite(.enabled(if: Node.isInstalled, "needs Node 24+")) struct WebAssemblyTests {
  private struct Job {
    var name: String
    var json: String
    var options: [String: Any]
    var app: String
  }

  @Test func drawsWhatTheAppDraws() throws {
    let grounds: [(String, PlateGround)] = [
      ("paper", .paper), ("black", .black.untextured), ("clear", .black.untextured.clear),
    ]
    // As `Packages/PlateWasm/Sources/PlateWasm/Exports.swift` names them.
    let layouts: [(String, PlateLayout)] = [
      ("card", .card),
      (
        "list",
        .glass(
          PlateFraming(aspect: 0.75, padding: 0.08, topInset: 0.04, bottomInset: 0.3, bowlZoom: 2.6)
        )
      ),
      ("square", .glass(PlateFraming(aspect: 1, padding: 0.08))),
      ("wide", .glass(PlateFraming(aspect: 1200 / 630, padding: 0.08))),
    ]
    var jobs: [Job] = []
    for (i, seed) in try Seeds.all().enumerated() {
      let json = String(decoding: try JSONEncoder().encode(seed.recipe), as: UTF8.self)
      let spec = PlateSpec(recipe: seed.recipe, number: i + 1)
      for style in PlateArtStyle.allCases {
        // The title card for every drink, and the grounds and other layouts in turn.
        let turn = (i % 3, 1 + i % (layouts.count - 1))
        for (l, g) in [(0, 0), (turn.1, turn.0)] {
          let (layout, ground) = (layouts[l], grounds[g])
          jobs.append(
            Job(
              name: "\(seed.recipe.id) \(style) \(layout.0) \(ground.0)", json: json,
              options: [
                "style": style.rawValue, "layout": layout.0, "ground": ground.0, "number": i + 1,
              ],
              app: PlateRenderer.svg(spec, style: style, layout: layout.1, ground: ground.1)))
        }
      }
    }
    #expect(jobs.count > 700)
    let web = try Node.draw(jobs.map { [$0.json, $0.options] })
    var failures: [String] = []
    for (job, svg) in zip(jobs, web) where svg != job.app {
      // The last printed digit may round differently: the two builds have their own `sin`.
      let d = svg.map { SVGCompare.diff(job.app, $0) } ?? "not drawn"
      if let d { failures.append("\(job.name): \(d)") }
    }
    #expect(
      failures.isEmpty,
      """
      web/plate/plate.wasm draws \(failures.count) of \(jobs.count) plates differently from the \
      app. If you changed the drawing, run scripts/plate-wasm and commit the file.
      \(failures.prefix(10).joined(separator: "\n"))
      """)
  }

  /// A recipe someone shared can hold anything: names in any script, a file cut short, nonsense.
  @Test func survivesAnyRecipe() throws {
    let recipe = try #require(try Seeds.all().first?.recipe)
    var odd = recipe
    odd.name = "ピニャ・コラーダ 🍍 & \"<b>\""
    odd.ingredients.append(RecipeIngredient(name: "", amount: .ml(1e300)))
    odd.ingredients.append(RecipeIngredient(name: "\u{301}lime", amount: .ml(-5), isGarnish: true))
    odd.steps = ["{", "{99999999999999999999:x}", "}{0:", "Float the {0:} on top"]
    var bare = recipe
    bare.name = ""
    bare.ingredients = []
    bare.steps = []
    for r in [odd, bare] {
      let json = String(decoding: try JSONEncoder().encode(r), as: UTF8.self)
      let app = PlateRenderer.svg(PlateSpec(recipe: r, number: 1), style: .riso)
      let web = try #require(try Node.draw([[json, ["number": 1]]])[0])
      let difference = SVGCompare.diff(app, web)
      #expect(difference == nil)
    }
    let refused = ["", "{", "[]", "{\"id\":\"x\"}", String(repeating: "[", count: 5000)]
    #expect(try Node.draw(refused.map { [$0, [String: Any]()] }).allSatisfy { $0 == nil })
  }
}

/// `web/plate/draw.ts`, which loads the module the way the website does.
private enum Node {
  static let isInstalled: Bool = {
    let version = try? run(["-p", "process.versions.node.split('.')[0]"])
    return (version.flatMap { Int($0.trimmed) } ?? 0) >= 24
  }()

  /// Draws `[recipe JSON, options]` each; nil for one it refused.
  static func draw(_ jobs: [[Any]]) throws -> [String?] {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let from = folder.appending(path: "in.json"), to = folder.appending(path: "out.json")
    try JSONSerialization.data(withJSONObject: jobs).write(to: from)
    let script = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "../../../../web/plate/draw.ts").standardizedFileURL
    _ = try run([script.path(), from.path(), to.path()])
    return try JSONDecoder().decode([String?].self, from: Data(contentsOf: to))
  }

  private static func run(_ arguments: [String]) throws -> String {
    let process = Process(), out = Pipe()
    process.executableURL = URL(filePath: "/usr/bin/env")
    process.arguments = ["node"] + arguments
    process.standardOutput = out
    try process.run()
    let text = try out.fileHandleForReading.readToEnd() ?? Data()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { throw Failure(status: process.terminationStatus) }
    return String(decoding: text, as: UTF8.self)
  }
  struct Failure: Error { var status: Int32 }
}
