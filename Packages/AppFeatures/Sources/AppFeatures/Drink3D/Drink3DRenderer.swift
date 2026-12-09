import CoreGraphics
import Foundation
import Metal
import MetalKit
import simd

/// Keep in sync with `DrawUniforms` in Drink3DShaders.metal.
struct DrawUniforms {
  var model: simd_float4x4
  var viewProj: simd_float4x4
  var camera: SIMD4<Float>
  var light: SIMD4<Float>
  var color: SIMD4<Float>
  var color2: SIMD4<Float>
  var params: SIMD4<Float>
  var kind: Int32
  var pad0: Int32 = 0
  var seed: Float
  var angle: Float
}

/// Keep in sync with `PostUniforms` in Drink3DShaders.metal.
struct PostUniforms {
  var size: SIMD2<Float>
  var seed: Float = 0
  var pad: Float = 0
  var glow: SIMD4<Float> = .zero
}

/// A small Metal renderer for painted drinks: lathed meshes, hand-painted textures (generated with
/// tools/drink3d/gen-textures.sh) and banded lighting. Light is painted, not computed: there is no
/// screen-space filter, only 4× MSAA and a final pass that fades every edge to black.
///
/// Chosen over RealityKit for full control of the shading (camera-fixed glass strokes, banded
/// light, per-drink tinting) and because stills must render offscreen and deterministically for
/// snapshots. The same code draws the live turntable into an MTKView.
@MainActor
final class Drink3DRenderer {
  static let shared: Drink3DRenderer? = try? Drink3DRenderer()

  let device: MTLDevice
  private let queue: MTLCommandQueue
  private let opaque: MTLRenderPipelineState
  private let blended: MTLRenderPipelineState
  private let background: MTLRenderPipelineState
  private let composite: MTLRenderPipelineState
  private let depthWrite: MTLDepthStencilState
  private let depthRead: MTLDepthStencilState
  private let textures: [MTLTexture]
  private var meshCache: [ProceduralDrink: (DrinkScene, [MTLBuffer])] = [:]
  private var targets: Targets?

  static let colorFormat = MTLPixelFormat.rgba16Float
  static let outputFormat = MTLPixelFormat.bgra8Unorm
  static let samples = 4

  enum RendererError: Error { case noDevice, noFunction(String), noTexture(String) }

  init() throws {
    guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
      throw RendererError.noDevice
    }
    self.device = device
    self.queue = queue
    let library = try device.makeDefaultLibrary(bundle: .module)
    func fn(_ name: String) throws -> MTLFunction {
      guard let f = library.makeFunction(name: name) else { throw RendererError.noFunction(name) }
      return f
    }

    func pipeline(
      vertex: String, fragment: String, format: MTLPixelFormat, blend: Bool, scene: Bool
    ) throws -> MTLRenderPipelineState {
      let d = MTLRenderPipelineDescriptor()
      d.vertexFunction = try fn(vertex)
      d.fragmentFunction = try fn(fragment)
      d.colorAttachments[0].pixelFormat = format
      if scene {
        d.rasterSampleCount = Self.samples
        d.depthAttachmentPixelFormat = .depth32Float
      }
      if blend {
        let c = d.colorAttachments[0]!
        c.isBlendingEnabled = true
        c.sourceRGBBlendFactor = .one
        c.destinationRGBBlendFactor = .oneMinusSourceAlpha
        c.sourceAlphaBlendFactor = .one
        c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
      }
      return try device.makeRenderPipelineState(descriptor: d)
    }
    opaque = try pipeline(
      vertex: "drink_vertex", fragment: "drink_fragment", format: Self.colorFormat, blend: false,
      scene: true)
    blended = try pipeline(
      vertex: "drink_vertex", fragment: "drink_fragment", format: Self.colorFormat, blend: true,
      scene: true)
    background = try pipeline(
      vertex: "fullscreen_vertex", fragment: "background_fragment", format: Self.colorFormat,
      blend: false, scene: true)
    composite = try pipeline(
      vertex: "fullscreen_vertex", fragment: "composite_fragment", format: Self.outputFormat,
      blend: false, scene: false)

    let dw = MTLDepthStencilDescriptor()
    dw.depthCompareFunction = .less
    dw.isDepthWriteEnabled = true
    depthWrite = device.makeDepthStencilState(descriptor: dw)!
    let dr = MTLDepthStencilDescriptor()
    dr.depthCompareFunction = .less
    dr.isDepthWriteEnabled = false
    depthRead = device.makeDepthStencilState(descriptor: dr)!

    let loader = MTKTextureLoader(device: device)
    textures = try ["liquid", "ice", "peel", "strokes", "rim"].map { name in
      guard let url = Bundle.module.url(forResource: "drink3d-\(name)", withExtension: "jpg") else {
        throw RendererError.noTexture(name)
      }
      return try loader.newTexture(
        URL: url,
        options: [
          .SRGB: false, .generateMipmaps: true,
          .textureStorageMode: MTLStorageMode.private.rawValue,
        ])
    }
  }

  // MARK: Public entry points

  /// Renders one still frame offscreen. `size` in pixels.
  func image(drink: ProceduralDrink, size: CGSize, angle: Float = 0) -> CGImage? {
    let width = Int(size.width), height = Int(size.height)
    guard width > 0, height > 0 else { return nil }
    let d = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: Self.outputFormat, width: width, height: height, mipmapped: false)
    d.usage = [.renderTarget, .shaderRead]
    d.storageMode = .shared
    guard let output = device.makeTexture(descriptor: d),
      let commands = queue.makeCommandBuffer()
    else { return nil }
    encode(drink: drink, angle: angle, output: output, commands: commands)
    commands.commit()
    commands.waitUntilCompleted()
    return Self.cgImage(from: output)
  }

  func makeCommandBuffer() -> MTLCommandBuffer? { queue.makeCommandBuffer() }

  /// Draws one frame into `output` (an offscreen texture or a drawable's texture).
  func encode(drink: ProceduralDrink, angle: Float, output: MTLTexture, commands: MTLCommandBuffer)
  {
    let targets = targets(width: output.width, height: output.height)
    let (scene, buffers) = mesh(for: drink)
    let size = SIMD2<Float>(Float(output.width), Float(output.height))
    let seed = Float(drink.seed % 997) / 97

    // Camera: slightly above the rim, 50mm-like, glass low in a portrait frame.
    let aspect = size.x / size.y
    let fovY: Float = 0.5
    let fitWidth = scene.radius * 2 / 0.58
    let fitHeight = scene.height / 0.5
    let visibleHeight = max(fitHeight, fitWidth / aspect)
    let distance = visibleHeight / 2 / tan(fovY / 2)
    let target = SIMD3<Float>(0, scene.height * 0.5 + visibleHeight * 0.07, 0)
    let elevation: Float = 0.3
    let eye = target + SIMD3<Float>(0, sin(elevation), cos(elevation)) * distance
    let viewProj =
      Self.perspective(fovY: fovY, aspect: aspect, near: 0.1, far: 50)
      * Self.lookAt(eye: eye, target: target)
    let model = simd_float4x4(simd_quatf(angle: angle, axis: [0, 1, 0]))
    let light = SIMD4<Float>(simd_normalize(SIMD3<Float>(-0.62, 0.62, 0.48)), 0)

    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = targets.msaa
    pass.colorAttachments[0].resolveTexture = targets.scene
    pass.colorAttachments[0].loadAction = .clear
    pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
    pass.colorAttachments[0].storeAction = .multisampleResolve
    pass.depthAttachment.texture = targets.depth
    pass.depthAttachment.loadAction = .clear
    pass.depthAttachment.clearDepth = 1
    pass.depthAttachment.storeAction = .dontCare
    guard let enc = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
    var post = PostUniforms(size: size, seed: seed, glow: [0.4, 0.55, 0.3, 0.35])
    enc.setRenderPipelineState(background)
    enc.setDepthStencilState(depthRead)
    enc.setFragmentBytes(&post, length: MemoryLayout<PostUniforms>.stride, index: 0)
    enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

    enc.setFrontFacing(.counterClockwise)
    for (i, t) in textures.enumerated() { enc.setFragmentTexture(t, index: i) }
    let liquidColor = scene.parts.first { $0.kind == .liquid }?.color ?? .zero
    func draw(_ index: Int, cull: MTLCullMode, blend: Bool) {
      let part = scene.parts[index]
      var u = DrawUniforms(
        model: part.kind == .floor ? matrix_identity_float4x4 : model, viewProj: viewProj,
        camera: SIMD4<Float>(eye, 1), light: light, color: part.color,
        color2: part.kind == .floor || part.kind == .ice ? liquidColor : part.color2,
        params: [scene.rimY, scene.baseY, scene.liquidY, scene.radius],
        kind: part.kind.rawValue, seed: seed, angle: angle)
      enc.setRenderPipelineState(blend ? blended : opaque)
      enc.setDepthStencilState(blend ? depthRead : depthWrite)
      enc.setCullMode(cull)
      enc.setVertexBuffer(buffers[index], offset: 0, index: 0)
      enc.setVertexBytes(&u, length: MemoryLayout<DrawUniforms>.stride, index: 1)
      enc.setFragmentBytes(&u, length: MemoryLayout<DrawUniforms>.stride, index: 1)
      enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: part.vertices.count)
    }
    func each(_ kinds: Set<MeshKind>, cull: MTLCullMode, blend: Bool) {
      for i in scene.parts.indices where kinds.contains(scene.parts[i].kind) {
        draw(i, cull: cull, blend: blend)
      }
    }
    each([.floor], cull: .none, blend: true)
    each([.ice, .peel], cull: .none, blend: false)
    each([.glass, .glassInner], cull: .front, blend: true)
    each([.liquid], cull: .front, blend: true)
    each([.liquid, .liquidTop], cull: .back, blend: true)
    each([.glassInner], cull: .back, blend: true)
    each([.glass, .glassRim], cull: .back, blend: true)
    enc.endEncoding()

    let final = MTLRenderPassDescriptor()
    final.colorAttachments[0].texture = output
    final.colorAttachments[0].loadAction = .dontCare
    final.colorAttachments[0].storeAction = .store
    guard let out = commands.makeRenderCommandEncoder(descriptor: final) else { return }
    out.setRenderPipelineState(composite)
    out.setFragmentTexture(targets.scene, index: 0)
    out.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    out.endEncoding()
  }

  // MARK: Internals

  private struct Targets {
    var width: Int, height: Int
    var msaa, scene, depth: MTLTexture
  }

  private func targets(width: Int, height: Int) -> Targets {
    if let t = targets, t.width == width, t.height == height { return t }
    func make(_ format: MTLPixelFormat, samples: Int) -> MTLTexture {
      let d = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: format, width: width, height: height, mipmapped: false)
      d.usage = [.renderTarget, .shaderRead]
      d.storageMode = .private
      if samples > 1 {
        d.textureType = .type2DMultisample
        d.sampleCount = samples
        d.usage = [.renderTarget]
      }
      return device.makeTexture(descriptor: d)!
    }
    let t = Targets(
      width: width, height: height, msaa: make(Self.colorFormat, samples: Self.samples),
      scene: make(Self.colorFormat, samples: 1), depth: make(.depth32Float, samples: Self.samples))
    targets = t
    return t
  }

  private func mesh(for drink: ProceduralDrink) -> (DrinkScene, [MTLBuffer]) {
    if let cached = meshCache[drink] { return cached }
    let scene = DrinkScene(drink: drink)
    let buffers = scene.parts.map { part in
      part.vertices.withUnsafeBytes {
        device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)!
      }
    }
    meshCache[drink] = (scene, buffers)
    return (scene, buffers)
  }

  static func cgImage(from texture: MTLTexture) -> CGImage? {
    let width = texture.width, height = texture.height
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    texture.getBytes(
      &bytes, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
    guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
    return CGImage(
      width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGBitmapInfo(
        rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
      provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
  }

  static func perspective(fovY: Float, aspect: Float, near: Float, far: Float) -> simd_float4x4 {
    let ys = 1 / tan(fovY / 2)
    let xs = ys / aspect
    let zs = far / (near - far)
    return simd_float4x4(
      columns: ([xs, 0, 0, 0], [0, ys, 0, 0], [0, 0, zs, -1], [0, 0, zs * near, 0]))
  }

  static func lookAt(eye: SIMD3<Float>, target: SIMD3<Float>) -> simd_float4x4 {
    let z = simd_normalize(eye - target)
    let x = simd_normalize(simd_cross([0, 1, 0], z))
    let y = simd_cross(z, x)
    return simd_float4x4(
      columns: (
        [x.x, y.x, z.x, 0], [x.y, y.y, z.y, 0], [x.z, y.z, z.z, 0],
        [-simd_dot(x, eye), -simd_dot(y, eye), -simd_dot(z, eye), 1]
      ))
  }
}
