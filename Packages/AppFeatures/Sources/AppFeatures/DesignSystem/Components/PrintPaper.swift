import CocktailPlates
import SwiftUI
import UIKit

extension View {
  /// In the riso skin, the whole app prints on one sheet of paper: the plates' paper tooth laid
  /// over every screen, sheet and menu, so the texture doesn't stop at a plate's edge (plates
  /// are drawn without their own, `RecipePlates.ground`). Put it once at the root.
  public func printPaper() -> some View {
    modifier(PrintPaper())
  }
}

private struct PrintPaper: ViewModifier {
  func body(content: Content) -> some View {
    content.background(PaperInstaller(visible: Skin.current == .riso))
  }
}

/// Puts one paper view on the app's window, above everything in it (sheets and menus included,
/// `zPosition` keeps it over views presented later), below the keyboard and alerts, which have
/// their own windows. It never takes touches. A view in the window, not a window of its own:
/// an extra window above the app's stops the navigation zoom transition from running.
private struct PaperInstaller: UIViewRepresentable {
  var visible: Bool

  func makeUIView(context: Context) -> InstallerView { InstallerView() }
  func updateUIView(_ uiView: InstallerView, context: Context) { uiView.visible = visible }

  final class InstallerView: UIView {
    var visible = false { didSet { paper?.isHidden = !visible } }
    private weak var paper: UIView?

    override func didMoveToWindow() {
      super.didMoveToWindow()
      guard let window, paper?.window !== window else { return }
      let paper = window.subviews.first { $0 is PaperView } ?? PaperView(frame: window.bounds)
      if paper.superview == nil { window.addSubview(paper) }
      paper.isHidden = !visible
      self.paper = paper
    }
  }
}

private final class PaperView: UIView {
  override init(frame: CGRect) {
    super.init(frame: frame)
    autoresizingMask = [.flexibleWidth, .flexibleHeight]
    isUserInteractionEnabled = false
    layer.zPosition = 10_000
    backgroundColor = UIColor(patternImage: Self.tile)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  /// 200 pt of paper at @3x, made once. Plain alpha, so it composites without a blend mode.
  static let tile = UIImage(
    cgImage: PlateTexture.paper(pixels: 600, scale: 3), scale: 3, orientation: .up)
}
