import CoreGraphics
import Foundation
import Metal
import QuartzCore
import simd

/// Which painterly treatment to use. Two takes for the #46 style pick.
public enum PaintTake: Int32, CaseIterable, Sendable, Hashable {
  /// Hard three-tone light, faceted forms, strong stroke filter, no lines.
  case planes = 0
  /// Softer two-tone light broken by strokes, smooth forms, lighter filter, broken ink contours.
  case inkWash = 1

  var title: String {
    switch self {
    case .planes: "A · Gouache planes"
    case .inkWash: "B · Ink & wash"
    }
  }

  var faceted: Bool { self == .planes }
  /// Kuwahara radius in points (scaled by the render scale).
  var strokeRadius: Float { self == .planes ? 4.2 : 1.6 }
  var ink: Float { self == .planes ? 0 : 0.9 }
}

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
  var take: Int32
  var seed: Float
  var pad: Float = 0
}

/// Keep in sync with `PostUniforms` in Drink3DShaders.metal.
struct PostUniforms {
  var size: SIMD2<Float>
  var direction: SIMD2<Float> = .zero
  var radius: Float = 0
  var ink: Float = 0
  var take: Int32 = 0
  var seed: Float = 0
  var glow: SIMD4<Float> = .zero
}

/// A small Metal renderer for painterly drinks: lathed meshes, banded "painted" lighting, then an
/// anisotropic Kuwahara pass that turns the render into directional strokes.
///
/// Chosen over RealityKit because the look lives in custom screen-space passes (structure tensor,
/// Kuwahara, ink) and the stills must render offscreen, deterministically, for snapshots.
@MainActor
final class Drink3DRenderer {
  static let shared: Drink3DRenderer? = try? Drink3DRenderer()

  let device: MTLDevice
  private let queue: MTLCommandQueue
  private let opaque: MTLRenderPipelineState
  private let blended: MTLRenderPipelineState
  private let background: MTLRenderPipelineState
  private let tensor: MTLRenderPipelineState
  private let blur: MTLRenderPipelineState
  private let kuwahara: MTLRenderPipelineState
  private let composite: MTLRenderPipelineState
  private let depthWrite: MTLDepthStencilState
  private let depthRead: MTLDepthStencilState
  private var meshCache: [MeshKey: (DrinkScene, [MTLBuffer])] = [:]
  private var targets: Targets?

  static let colorFormat = MTLPixelFormat.rgba16Float
  static let outputFormat = MTLPixelFormat.bgra8Unorm

  private struct MeshKey: Hashable {
    var drink: ProceduralDrink
    var faceted: Bool
  }

  enum RendererError: Error { case noDevice, noLibrary }

  init() throws {
    guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
      throw RendererError.noDevice
    }
    self.device = device
    self.queue = queue
    let library = try device.makeDefaultLibrary(bundle: .module)
    func fn(_ name: String) throws -> MTLFunction {
      guard let f = library.makeFunction(name: name) else { throw RendererError.noLibrary }
      return f
    }

    func scenePipeline(blend: Bool) throws -> MTLRenderPipelineState {
      let d = MTLRenderPipelineDescriptor()
      d.vertexFunction = try fn("drink_vertex")
      d.fragmentFunction = try fn("drink_fragment")
      d.colorAttachments[0].pixelFormat = Self.colorFormat
      d.colorAttachments[1].pixelFormat = Self.colorFormat
      d.depthAttachmentPixelFormat = .depth32Float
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
    func postPipeline(_ fragment: String, format: MTLPixelFormat, gbuffer: Bool = false) throws
      -> MTLRenderPipelineState
    {
      let d = MTLRenderPipelineDescriptor()
      d.vertexFunction = try fn("fullscreen_vertex")
      d.fragmentFunction = try fn(fragment)
      d.colorAttachments[0].pixelFormat = format
      if gbuffer {
        d.colorAttachments[1].pixelFormat = Self.colorFormat
        d.colorAttachments[1].writeMask = []
        d.depthAttachmentPixelFormat = .depth32Float
      }
      return try device.makeRenderPipelineState(descriptor: d)
    }
    opaque = try scenePipeline(blend: false)
    blended = try scenePipeline(blend: true)
    background = try postPipeline("background_fragment", format: Self.colorFormat, gbuffer: true)
    tensor = try postPipeline("tensor_fragment", format: Self.colorFormat)
    blur = try postPipeline("blur_fragment", format: Self.colorFormat)
    kuwahara = try postPipeline("kuwahara_fragment", format: Self.colorFormat)
    composite = try postPipeline("composite_fragment", format: Self.outputFormat)

    let dw = MTLDepthStencilDescriptor()
    dw.depthCompareFunction = .less
    dw.isDepthWriteEnabled = true
    depthWrite = device.makeDepthStencilState(descriptor: dw)!
    let dr = MTLDepthStencilDescriptor()
    dr.depthCompareFunction = .less
    dr.isDepthWriteEnabled = false
    depthRead = device.makeDepthStencilState(descriptor: dr)!
  }

  // MARK: Public entry points

  /// Renders one still frame offscreen. `size` in pixels.
  func image(
    drink: ProceduralDrink, take: PaintTake, size: CGSize, scale: CGFloat, angle: Float = 0
  ) -> CGImage? {
    let width = Int(size.width), height = Int(size.height)
    guard width > 0, height > 0 else { return nil }
    let d = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: Self.outputFormat, width: width, height: height, mipmapped: false)
    d.usage = [.renderTarget, .shaderRead]
    d.storageMode = .shared
    guard let output = device.makeTexture(descriptor: d),
      let commands = queue.makeCommandBuffer()
    else { return nil }
    encode(
      drink: drink, take: take, angle: angle, scale: Float(scale), output: output,
      commands: commands)
    commands.commit()
    commands.waitUntilCompleted()
    return Self.cgImage(from: output)
  }

  /// Draws one frame into `output` (e.g. a drawable's texture).
  func encode(
    drink: ProceduralDrink, take: PaintTake, angle: Float, scale: Float, output: MTLTexture,
    commands: MTLCommandBuffer
  ) {
    let targets = targets(width: output.width, height: output.height)
    let (scene, buffers) = mesh(for: drink, faceted: take.faceted)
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
    let elevation: Float = 0.27
    let eye = target + SIMD3<Float>(0, sin(elevation), cos(elevation)) * distance
    let viewProj =
      Self.perspective(fovY: fovY, aspect: aspect, near: 0.1, far: 50)
      * Self.lookAt(eye: eye, target: target)
    let model = simd_float4x4(simd_quatf(angle: angle, axis: [0, 1, 0]))
    let light = SIMD4<Float>(simd_normalize(SIMD3<Float>(-0.62, 0.62, 0.48)), 0)

    // 1. Scene.
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = targets.scene
    pass.colorAttachments[0].loadAction = .clear
    pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
    pass.colorAttachments[0].storeAction = .store
    pass.colorAttachments[1].texture = targets.gbuffer
    pass.colorAttachments[1].loadAction = .clear
    pass.colorAttachments[1].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 100)
    pass.colorAttachments[1].storeAction = .store
    pass.depthAttachment.texture = targets.depth
    pass.depthAttachment.loadAction = .clear
    pass.depthAttachment.clearDepth = 1
    pass.depthAttachment.storeAction = .dontCare
    guard let enc = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
    var post = PostUniforms(
      size: size, take: take.rawValue, seed: seed, glow: [0.4, 0.55, 0.3, 0.35])
    enc.setRenderPipelineState(background)
    enc.setDepthStencilState(depthRead)
    enc.setFragmentBytes(&post, length: MemoryLayout<PostUniforms>.stride, index: 0)
    enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

    enc.setFrontFacing(.counterClockwise)
    let liquidColor = scene.parts.first { $0.kind == .liquid }?.color ?? .zero
    func draw(_ index: Int, cull: MTLCullMode, blend: Bool) {
      let part = scene.parts[index]
      var u = DrawUniforms(
        model: part.kind == .floor ? matrix_identity_float4x4 : model, viewProj: viewProj,
        camera: SIMD4<Float>(eye, 1), light: light, color: part.color,
        color2: part.kind == .floor ? liquidColor : part.color2,
        params: [scene.rimY, scene.baseY, scene.liquidY, scene.radius],
        kind: part.kind.rawValue, take: take.rawValue, seed: seed)
      enc.setRenderPipelineState(blend ? blended : opaque)
      enc.setDepthStencilState(blend ? depthRead : depthWrite)
      enc.setCullMode(cull)
      enc.setVertexBuffer(buffers[index], offset: 0, index: 0)
      enc.setVertexBytes(&u, length: MemoryLayout<DrawUniforms>.stride, index: 1)
      enc.setFragmentBytes(&u, length: MemoryLayout<DrawUniforms>.stride, index: 1)
      enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: part.vertices.count)
    }
    let indices = scene.parts.indices
    for i in indices where scene.parts[i].kind == .floor { draw(i, cull: .none, blend: true) }
    for i in indices where [.ice, .garnish, .citrusWheel].contains(scene.parts[i].kind) {
      draw(i, cull: .none, blend: false)
    }
    for i in indices where scene.parts[i].kind == .glass { draw(i, cull: .front, blend: true) }
    for i in indices where scene.parts[i].kind == .liquid { draw(i, cull: .front, blend: true) }
    for i in indices where [.liquid, .liquidTop].contains(scene.parts[i].kind) {
      draw(i, cull: .back, blend: true)
    }
    for i in indices where [.glass, .glassRim].contains(scene.parts[i].kind) {
      draw(i, cull: .back, blend: true)
    }
    enc.endEncoding()

    // 2. Structure tensor, blurred.
    fullscreen(commands, tensor, into: targets.tensorA, textures: [targets.scene], post: &post)
    post.direction = [1, 0]
    fullscreen(commands, blur, into: targets.tensorB, textures: [targets.tensorA], post: &post)
    post.direction = [0, 1]
    fullscreen(commands, blur, into: targets.tensorA, textures: [targets.tensorB], post: &post)
    // 3. Paint.
    post.radius = take.strokeRadius * scale
    fullscreen(
      commands, kuwahara, into: targets.paint, textures: [targets.scene, targets.tensorA],
      post: &post)
    // 4. Composite.
    post.ink = take.ink
    fullscreen(
      commands, composite, into: output, textures: [targets.paint, targets.gbuffer], post: &post)
  }

  // MARK: Internals

  private struct Targets {
    var width: Int, height: Int
    var scene, gbuffer, depth, tensorA, tensorB, paint: MTLTexture
  }

  private func targets(width: Int, height: Int) -> Targets {
    if let t = targets, t.width == width, t.height == height { return t }
    func make(_ format: MTLPixelFormat) -> MTLTexture {
      let d = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: format, width: width, height: height, mipmapped: false)
      d.usage = [.renderTarget, .shaderRead]
      d.storageMode = .private
      return device.makeTexture(descriptor: d)!
    }
    let t = Targets(
      width: width, height: height, scene: make(Self.colorFormat), gbuffer: make(Self.colorFormat),
      depth: make(.depth32Float), tensorA: make(Self.colorFormat), tensorB: make(Self.colorFormat),
      paint: make(Self.colorFormat))
    targets = t
    return t
  }

  private func mesh(for drink: ProceduralDrink, faceted: Bool) -> (DrinkScene, [MTLBuffer]) {
    let key = MeshKey(drink: drink, faceted: faceted)
    if let cached = meshCache[key] { return cached }
    let scene = DrinkScene(drink: drink, faceted: faceted)
    let buffers = scene.parts.map { part in
      part.vertices.withUnsafeBytes {
        device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)!
      }
    }
    meshCache[key] = (scene, buffers)
    return (scene, buffers)
  }

  private func fullscreen(
    _ commands: MTLCommandBuffer, _ pipeline: MTLRenderPipelineState, into target: MTLTexture,
    textures: [MTLTexture], post: inout PostUniforms
  ) {
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = target
    pass.colorAttachments[0].loadAction = .dontCare
    pass.colorAttachments[0].storeAction = .store
    guard let enc = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
    enc.setRenderPipelineState(pipeline)
    for (i, t) in textures.enumerated() { enc.setFragmentTexture(t, index: i) }
    enc.setFragmentBytes(&post, length: MemoryLayout<PostUniforms>.stride, index: 0)
    enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    enc.endEncoding()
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
    let ys = 1 / tan(fovY / 2), xs = ys / aspect, zs = far / (near - far)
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
