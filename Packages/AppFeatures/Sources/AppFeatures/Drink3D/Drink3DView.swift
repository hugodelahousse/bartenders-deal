import MetalKit
import RecipeKit
import SwiftUI

/// A painted 3D drink as a still frame (deterministic, for routes and snapshots).
struct Drink3DStill: View {
  var drink: ProceduralDrink
  var angle: Float = 0
  @Environment(\.displayScale) private var scale

  var body: some View {
    GeometryReader { proxy in
      let size = CGSize(
        width: (proxy.size.width * scale).rounded(), height: (proxy.size.height * scale).rounded())
      if let image = Drink3DRenderer.shared?.image(drink: drink, size: size, angle: angle) {
        Image(decorative: image, scale: scale)
          .resizable()
          .accessibilityLabel("3D drink")
      } else {
        Color.black
      }
    }
    .background(Color.black)
  }
}

/// The live drink: a slow turntable, drag to spin. Under tests it shows the still frame instead,
/// so snapshots stay deterministic.
struct Drink3DTurntable: View {
  var drink: ProceduralDrink
  var angle: Float = 0

  private static let isTesting = NSClassFromString("XCTestCase") != nil

  var body: some View {
    if Self.isTesting {
      Drink3DStill(drink: drink, angle: angle)
    } else {
      Drink3DMetalView(drink: drink, startAngle: angle)
        .background(Color.black)
    }
  }
}

private struct Drink3DMetalView: UIViewRepresentable {
  var drink: ProceduralDrink
  var startAngle: Float

  func makeCoordinator() -> Coordinator { Coordinator(drink: drink, angle: startAngle) }

  func makeUIView(context: Context) -> MTKView {
    let view = MTKView(frame: .zero, device: Drink3DRenderer.shared?.device)
    view.colorPixelFormat = Drink3DRenderer.outputFormat
    view.preferredFramesPerSecond = 60
    view.isOpaque = true
    view.backgroundColor = .black
    view.delegate = context.coordinator
    view.addGestureRecognizer(
      UIPanGestureRecognizer(
        target: context.coordinator, action: #selector(Coordinator.pan(_:))))
    return view
  }

  func updateUIView(_ view: MTKView, context: Context) { context.coordinator.drink = drink }

  @MainActor final class Coordinator: NSObject, MTKViewDelegate {
    var drink: ProceduralDrink
    var angle: Float
    private var last = CACurrentMediaTime()
    private var velocity: Float = 0.35
    private var dragging = false

    init(drink: ProceduralDrink, angle: Float) {
      self.drink = drink
      self.angle = angle
    }

    @objc func pan(_ gesture: UIPanGestureRecognizer) {
      let dx = Float(gesture.translation(in: gesture.view).x)
      gesture.setTranslation(.zero, in: gesture.view)
      angle += dx * 0.01
      dragging = gesture.state == .began || gesture.state == .changed
      if !dragging {
        let v = Float(gesture.velocity(in: gesture.view).x) * 0.01
        velocity = max(-4, min(4, v))
      }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
      let now = CACurrentMediaTime()
      let dt = Float(min(now - last, 0.1))
      last = now
      if !dragging {
        angle += velocity * dt
        // Ease back to the idle turntable speed after a flick.
        velocity += (0.35 - velocity) * min(1, dt * 1.5)
      }
      guard let renderer = Drink3DRenderer.shared, let drawable = view.currentDrawable,
        let commands = renderer.makeCommandBuffer()
      else { return }
      renderer.encode(drink: drink, angle: angle, output: drawable.texture, commands: commands)
      commands.present(drawable)
      commands.commit()
    }
  }
}

/// The #46 spike: the Negroni with a big rock and an orange twist resting in the drink.
/// Routes `drink3d/iba.negroni` (still) and `drink3d/iba.negroni/turntable` (live).
struct Drink3DShowcase: View {
  var recipe: Recipe
  var live = false
  var ice = true
  var angle: Float = 0.35

  var drink: ProceduralDrink {
    var drink = ProceduralDrink(recipe: recipe)
    if recipe.id == "iba.negroni" {
      // The bar's usual Negroni: one big rock and an orange twist instead of the IBA half slice.
      drink.ice = .bigCube
      drink.garnishes = [.twist(RGBA(hex: 0xF28A1E))]
    }
    if !ice { drink.ice = .none }
    return drink
  }

  var body: some View {
    VStack(spacing: 0) {
      Text(recipe.name)
        .font(.title2.weight(.semibold))
        .foregroundStyle(Theme.Colors.textPrimary.color)
        .padding(.top, 8)
      Group {
        if live {
          Drink3DTurntable(drink: drink, angle: angle)
        } else {
          Drink3DStill(drink: drink, angle: angle)
        }
      }
      .aspectRatio(2 / 3, contentMode: .fit)
      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.black)
  }
}
