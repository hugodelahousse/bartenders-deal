import CoreGraphics
import Foundation
import Testing

@testable import CocktailPlates

@Test func profileRiso() throws {
  guard ProcessInfo.processInfo.environment["PLATE_PROFILE"] != nil else { return }
  let clock = ContinuousClock()
  func ms(_ d: Duration) -> String {
    String(
      format: "%.1f", Double(d.components.attoseconds) / 1e15 + Double(d.components.seconds) * 1000)
  }
  let box = CGRect(x: 0, y: 0, width: 300, height: 400)
  for (w, h) in [(480, 640), (1170, 1560)] {
    let t1 = clock.measure {
      _ = PlateFilter.grain.mask(
        box: box.insetBy(dx: 0.001 * Double(w), dy: 0), width: w, height: h)
    }
    let t2 = clock.measure {
      _ = PlateFilter.paper.mask(
        box: box.insetBy(dx: 0.001 * Double(w), dy: 0), width: w, height: h)
    }
    print("noise grain \(w)x\(h): \(ms(t1)) ms, paper: \(ms(t2)) ms")
  }
  let seeds = try Seeds.all()
  let spec = PlateSpec(recipe: seeds[60].recipe, number: 61)
  for style in PlateArtStyle.allCases {
    let scene = PlateRenderer.scene(spec, style: style, layout: .card)
    _ = SceneRenderer(scene, width: 1170, height: 1560).render()
    let t = clock.measure {
      for _ in 0..<10 { _ = SceneRenderer(scene, width: 1170, height: 1560).render() }
    }
    let tb = clock.measure {
      for _ in 0..<10 { _ = PlateRenderer.scene(spec, style: style, layout: .card) }
    }
    print("\(style) card 1170 warm: draw \(ms(t / 10)) ms, build scene \(ms(tb / 10)) ms")
  }
}
