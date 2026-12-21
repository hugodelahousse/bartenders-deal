import SwiftUI
import Testing
import UIKit

@testable import AppFeatures

/// Over a list, the page's title item ("+", the scanner, the bar switcher) is outside what SwiftUI
/// gives VoiceOver; `LargeTitleTouches` hands it back (#187).
@MainActor
@Suite struct LargeTitleAccessibilityTests {
  @Test(arguments: ["recipes", "ingredients"])
  func titleItemIsReachable(route: String) async throws {
    let view = try #require(Routes.named(route)).makeView()
    let window = UIWindow(frame: .init(x: 0, y: 0, width: 402, height: 874))
    if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
      window.windowScene = scene
    }
    window.rootViewController = UIHostingController(rootView: view)
    window.isHidden = false
    defer { window.isHidden = true }

    var elements: [Any] = []
    for _ in 0..<50 where elements.isEmpty {
      window.layoutIfNeeded()
      elements = standIn(in: window)?.accessibilityElements ?? []
      try await Task.sleep(for: .milliseconds(50))
    }
    let title = try #require(elements.first as? UIView)
    #expect(title.bounds.height > 0)
  }

  private func standIn(in view: UIView) -> LargeTitleTouches.ForwardingView? {
    if let found = view as? LargeTitleTouches.ForwardingView { return found }
    return view.subviews.lazy.compactMap { standIn(in: $0) }.first
  }
}
