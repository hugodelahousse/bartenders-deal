import CoreGraphics
import Foundation
import Metal

/// The riso filters' fractal noise on the GPU: the same SVG turbulence as `Turbulence`, one
/// thread per pixel. Nil where there's no Metal device (the CPU version is used instead).
///
/// The kernel is compiled from source on first use (once per launch, a few tens of ms, off the
/// main thread like all rendering). Masks are cached by `PlateFilter.mask`, so a size is computed
/// once.
final class GPUNoise: @unchecked Sendable {
  // Metal devices, queues and pipeline states are thread-safe; the class holds nothing else.
  static let shared: GPUNoise? = GPUNoise()

  private let device: MTLDevice
  private let queue: MTLCommandQueue
  private let pipeline: MTLComputePipelineState

  private init?() {
    guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
      let library = try? device.makeLibrary(source: Self.source, options: nil),
      let function = library.makeFunction(name: "turbulence"),
      let pipeline = try? device.makeComputePipelineState(function: function)
    else { return nil }
    self.device = device
    self.queue = queue
    self.pipeline = pipeline
  }

  /// Same layout as `Params` in the kernel.
  private struct Params {
    var origin: SIMD2<Float>
    var step: SIMD2<Float>
    var frequency: Float
    var scale: Float
    var bias: Float
    var octaves: Int32
    var width: UInt32
    var height: UInt32
  }

  /// The filter's alpha over `box` at `width`×`height`, one byte a pixel; nil if the GPU fails.
  func mask(_ filter: PlateFilter, box: CGRect, width: Int, height: Int) -> [UInt8]? {
    let gen = filter.turbulence
    let lattice = gen.lattice
    let gradient = gen.gradient.map { SIMD2<Float>(Float($0.x), Float($0.y)) }
    var params = Params(
      origin: SIMD2(Float(box.minX), Float(box.minY)),
      step: SIMD2(Float(box.width / Double(width)), Float(box.height / Double(height))),
      frequency: Float(filter.frequency), scale: Float(filter.alphaScale),
      bias: Float(filter.alphaBias), octaves: Int32(filter.octaves), width: UInt32(width),
      height: UInt32(height))
    guard
      let out = device.makeBuffer(length: width * height, options: .storageModeShared),
      let latticeBuffer = lattice.withUnsafeBytes({
        device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)
      }),
      let gradientBuffer = gradient.withUnsafeBytes({
        device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)
      }),
      let commands = queue.makeCommandBuffer(),
      let encoder = commands.makeComputeCommandEncoder()
    else { return nil }
    encoder.setComputePipelineState(pipeline)
    encoder.setBytes(&params, length: MemoryLayout<Params>.stride, index: 0)
    encoder.setBuffer(latticeBuffer, offset: 0, index: 1)
    encoder.setBuffer(gradientBuffer, offset: 0, index: 2)
    encoder.setBuffer(out, offset: 0, index: 3)
    let w = pipeline.threadExecutionWidth
    let h = max(1, pipeline.maxTotalThreadsPerThreadgroup / w)
    encoder.dispatchThreads(
      MTLSize(width: width, height: height, depth: 1),
      threadsPerThreadgroup: MTLSize(width: w, height: h, depth: 1))
    encoder.endEncoding()
    commands.commit()
    commands.waitUntilCompleted()
    guard commands.status == .completed else { return nil }
    return [UInt8](UnsafeRawBufferPointer(start: out.contents(), count: width * height))
  }

  private static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct Params {
      float2 origin;
      float2 step;
      float frequency;
      float scale;
      float bias;
      int octaves;
      uint width;
      uint height;
    };

    // SVG 1.1 feTurbulence noise2, as in Turbulence.swift.
    static float noise2(float x, float y, constant int *l, constant float2 *g) {
      float tx = x + 4096.0, ty = y + 4096.0;
      int ix = int(tx), iy = int(ty);
      int bx0 = ix & 255, bx1 = (bx0 + 1) & 255, by0 = iy & 255, by1 = (by0 + 1) & 255;
      float rx0 = tx - float(ix), rx1 = rx0 - 1.0, ry0 = ty - float(iy), ry1 = ry0 - 1.0;
      int i = l[bx0], j = l[bx1];
      int b00 = l[i + by0], b10 = l[j + by0], b01 = l[i + by1], b11 = l[j + by1];
      float sx = rx0 * rx0 * (3.0 - 2.0 * rx0), sy = ry0 * ry0 * (3.0 - 2.0 * ry0);
      float u = rx0 * g[b00].x + ry0 * g[b00].y, v = rx1 * g[b10].x + ry0 * g[b10].y;
      float a = u + sx * (v - u);
      u = rx0 * g[b01].x + ry1 * g[b01].y;
      v = rx1 * g[b11].x + ry1 * g[b11].y;
      float b = u + sx * (v - u);
      return a + sy * (b - a);
    }

    kernel void turbulence(
      constant Params &p [[buffer(0)]], constant int *lattice [[buffer(1)]],
      constant float2 *gradient [[buffer(2)]], device uchar *out [[buffer(3)]],
      uint2 gid [[thread_position_in_grid]]
    ) {
      if (gid.x >= p.width || gid.y >= p.height) return;
      float x = p.origin.x + (float(gid.x) + 0.5) * p.step.x;
      float y = p.origin.y + (float(gid.y) + 0.5) * p.step.y;
      float sum = 0.0, vx = x * p.frequency, vy = y * p.frequency, ratio = 1.0;
      for (int o = 0; o < p.octaves; o++) {
        sum += noise2(vx, vy, lattice, gradient) / ratio;
        vx *= 2.0;
        vy *= 2.0;
        ratio *= 2.0;
      }
      float n = clamp((sum + 1.0) / 2.0, 0.0, 1.0);
      float a = clamp(p.scale * n + p.bias, 0.0, 1.0);
      out[gid.y * p.width + gid.x] = uchar(a * 255.0 + 0.5);
    }
    """
}
