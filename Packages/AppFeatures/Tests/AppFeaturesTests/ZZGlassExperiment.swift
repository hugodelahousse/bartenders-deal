import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import AppFeatures

@MainActor
@Suite struct ZZGlassExperiment {
  func capture(_ id: String, _ style: UIUserInterfaceStyle, wait: Double) async throws -> UIImage {
    let route = try #require(Routes.named(id))
    let vc = UIHostingController(rootView: route.makeView())
    let strategy: Snapshotting<UIViewController, UIImage> = .wait(
      for: wait, on: .image(on: .phone(style), drawHierarchyInKeyWindow: true))
    return try await withCheckedThrowingContinuation { c in
      strategy.snapshot(vc).run { c.resume(returning: $0) }
    }
  }

  @Test func interleaved() async throws {
    for w in [0.0] {
      for i in 0..<12 {
        _ = try await capture(i % 2 == 0 ? "gallery" : "gallery-detail-paper", .dark, wait: 0)
        let img = try await capture("gallery-controls", .light, wait: w)
        try img.pngData()!.write(to: URL(fileURLWithPath: "/tmp/glassexp-w\(w)-\(i).png"))
      }
    }
  }
}
