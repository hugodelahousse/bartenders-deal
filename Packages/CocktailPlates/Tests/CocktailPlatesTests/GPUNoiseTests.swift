import CoreGraphics
import Testing

@testable import CocktailPlates

/// The GPU noise matches the CPU reference (single vs double precision: a level or two of 255).
@Suite struct GPUNoiseTests {
  @Test(arguments: [PlateFilter.grain, .drinkGrain, .paper])
  func matchesCPU(filter: PlateFilter) throws {
    let gpu = try #require(GPUNoise.shared, "no Metal device")
    let box = CGRect(x: 12.5, y: 30, width: 180, height: 240)
    let a = try #require(gpu.mask(filter, box: box, width: 300, height: 400))
    let b = filter.cpuMask(box: box, width: 300, height: 400)
    let off = zip(a, b).filter { abs(Int($0) - Int($1)) > 2 }.count
    #expect(
      Double(off) / Double(b.count) < 0.001, "\(off) of \(b.count) pixels differ by more than 2")
  }
}
