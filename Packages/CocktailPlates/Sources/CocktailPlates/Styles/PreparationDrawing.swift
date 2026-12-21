import CoreGraphics
import Foundation
import RecipeKit

/// Keep the same camera and ink passes when lifting the moving parts off the print.
/// A settled plate always uses the original depth ordering, including submerged fruit.
struct PreparationDrawing {
  let scene: PlateScene
  let view: PlateView
  let liquidInk: PlateColor
  let key: PlateColor
  let liquidShift: P2
  let foamDots: [CGRect]
  let liquidStart: Int
  let iceStart: Int
  let cubes: [(IcePiece, [PlateNode])]
  let garnishStart: Int
  let capStart: Int
  let marksStart: Int
}

/// Resting places measured from the center of the rim, in rim diameters.
/// Fill the lower rows first so new arrivals always have support.
public struct PreparationChip: Sendable {
  public let center: CGPoint
  public let radius: Double
  public let angle: Double
  public let rounded: Bool

  static func mound(_ model: DrinkModel) -> [Self] {
    guard model.isNative, let ice = model.spec.appearance?.extraIce else { return [] }
    let rounded = ice == .pebble
    let rows = rounded ? 4 : 7
    let radius = rounded ? 0.063 : 0.032
    var random = SeededRandom(seed: plateHash(model.spec.seedName + "topUp"))
    var chips: [Self] = []
    for row in 0..<rows {
      let height = Double(row) / Double(rows - 1)
      let width = 0.43 * sqrt(1 - height * 0.91)
      let count = Int(width / radius) + 2
      var layer: [Self] = []
      for column in 0..<count {
        let x = width * (Double(column) * 2 / Double(count - 1) - 1)
        let y = 0.027 - height * 0.19 + (random.next() - 0.5) * radius
        let r = radius * (0.7 + random.next() * 0.4)
        layer.append(
          Self(center: CGPoint(x: x, y: y), radius: r, angle: random.next() * tau, rounded: rounded)
        )
      }
      while !layer.isEmpty {
        chips.append(layer.remove(at: Int(random.next() * Double(layer.count))))
      }
    }
    return chips
  }

  func nodes(at c: P2, radius r: Double, angle: Double, engraved: Bool = false) -> [PlateNode] {
    var shape = PathData()
    if rounded {
      shape.addEllipse(c, r, r * 0.87)
    } else {
      let a = P2(cos(angle), sin(angle)) * r, b = P2(-a.y, a.x)
      shape.add(
        [c - a - b * 0.6, c + a * 0.4 - b, c + a + b * 0.45, c - a * 0.28 + b], closed: true)
    }
    let frost = engraved ? PlateColor("#e9e2d4") : PlateColor("#e6f4ff")
    return [
      .path(
        shape,
        paint(
          fill: .color(PlateColor("#accadb")), fillOpacity: engraved ? 0.32 : 0.53, stroke: frost,
          width: r * 0.13,
          strokeOpacity: 0.81)),
      .ellipse(
        c - P2(0.27, 0.3) * r, rx: r * 0.39, ry: r * 0.2, rotation: nil,
        paint(fill: .color(frost), fillOpacity: 0.87)),
    ]
  }
}
