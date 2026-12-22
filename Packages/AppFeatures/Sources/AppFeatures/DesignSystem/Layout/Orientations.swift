import UIKit

/// Which ways up the app goes. An ordinary iPhone stays portrait; a display nearly as wide as it's
/// tall (iPhone Duo, closed too, so it can stand like a tent) and iPad turn any way.
///
/// Decided here rather than in Info.plist, which can't tell the two kinds of iPhone apart. Info.plist
/// keeps an ordinary iPhone launching in portrait.
public final class OrientationDelegate: NSObject, UIApplicationDelegate {
  public func application(
    _ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?
  ) -> UIInterfaceOrientationMask {
    if UIDevice.current.userInterfaceIdiom == .pad { return .all }
    guard let screen = window?.windowScene?.screen else { return .portrait }
    return Self.orientations(display: screen.bounds.size)
  }

  /// iPhone Duo's displays are 0.69 and 0.70 as wide as tall; every other iPhone is 0.56 or less.
  static func orientations(display: CGSize) -> UIInterfaceOrientationMask {
    let (short, long) = (min(display.width, display.height), max(display.width, display.height))
    return long > 0 && short / long > 0.62 ? .allButUpsideDown : .portrait
  }
}
