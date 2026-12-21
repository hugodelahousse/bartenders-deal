import UIKit

/// Calls `onFrame` on every display refresh until it returns false.
@MainActor
final class FrameTicker: NSObject {
  private let onFrame: @MainActor (CADisplayLink) -> Bool

  init(onFrame: @escaping @MainActor (CADisplayLink) -> Bool) {
    self.onFrame = onFrame
    super.init()
    CADisplayLink(target: self, selector: #selector(tick)).add(to: .main, forMode: .common)
  }

  @objc private func tick(_ link: CADisplayLink) {
    if !onFrame(link) { link.invalidate() }
  }
}
