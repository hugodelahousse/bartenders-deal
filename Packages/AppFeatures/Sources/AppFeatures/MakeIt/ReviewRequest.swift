import UIKit

/// The system's App Store rating prompt. The system decides whether it shows.
///
/// StoreKit is loaded on the first ask instead of linked: linking it makes every launch load ~770
/// more system libraries before `main`, 0.9 s of cold launch on the simulator (#187). Don't
/// `import StoreKit` in the app's sources; `scripts/check` fails if one does.
@MainActor
enum ReviewRequest {
  static func show() async {
    let controller = await controllerClass()
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }),
      let controller, controller.responds(to: request)
    else { return }
    _ = controller.perform(request, with: scene)
  }

  /// `SKStoreReviewController.requestReview(in:)`, StoreKit's Objective-C API.
  static let request = NSSelectorFromString("requestReviewInScene:")

  static func controllerClass() async -> NSObject.Type? {
    guard await load() else { return nil }
    return NSClassFromString("SKStoreReviewController") as? NSObject.Type
  }

  /// Off the main actor: loading takes long enough to drop frames.
  @concurrent private nonisolated static func load() async -> Bool {
    dlopen("/System/Library/Frameworks/StoreKit.framework/StoreKit", RTLD_NOW) != nil
  }
}
