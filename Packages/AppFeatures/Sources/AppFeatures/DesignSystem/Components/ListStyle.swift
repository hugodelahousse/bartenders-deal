import SwiftUI
import UIKit

// The app's long lists (Recipes, Ingredients) are plain `List`s on the page's background: the
// system spaces rows and sections and draws the separators (aligned to the text, midway between
// rows); we only set the gutter and colours.

extension View {
  /// A plain list on the page's background.
  func pageList() -> some View { modifier(PageList()) }

  /// An item of a `pageList`: inset by the gutter, a hairline under it.
  /// `isSelected`: its page is open beside the list.
  func pageListRow(isSelected: Bool = false) -> some View {
    listRowInsets(.horizontal, Theme.Space.gutter)
      .listRowBackground(
        RoundedRectangle(cornerRadius: Theme.Radius.surface, style: .continuous)
          .fill(isSelected ? Color.dsSurface : Color.clear)
          .padding(.horizontal, Theme.Space.s)
      )
      .listRowSeparatorTint(Color.hairline)
  }

  /// Something on a `pageList` that isn't an item (a header, a search field, chips, a button):
  /// no separator, inset by the gutter unless `gutter` is false.
  func pageListChrome(gutter: Bool = true) -> some View {
    listRowInsets(.horizontal, gutter ? Theme.Space.gutter : 0)
      // The system's row inset is for items; chrome stacks tight under the title.
      .listRowInsets(.vertical, Theme.Space.xs)
      .listRowBackground(Color.clear)
      .listRowSeparator(.hidden)
  }

  /// A section's title, as its header: it pins under the navigation bar while its rows scroll,
  /// until the next section's header pushes it up under the bar's scroll edge.
  func pageListSectionHeader() -> some View {
    padding(.horizontal, Theme.Space.xs)
      .listRowInsets(.horizontal, Theme.Space.gutter)
      .listRowInsets(.vertical, Theme.Space.s)
  }
}

private struct PageList: ViewModifier {
  @Environment(\.titleDrop) private var titleDrop

  func body(content: Content) -> some View {
    GeometryReader { proxy in
      content
        .listStyle(.plain)
        .listSectionSpacing(Theme.Space.l)
        .contentMargins(.top, titleDrop, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .background(Color.dsBackground)
        .overlay(alignment: .top) {
          LargeTitleTouches()
            .frame(height: proxy.safeAreaInsets.top + titleDrop)
            .offset(y: -proxy.safeAreaInsets.top)
        }
    }
  }
}

/// Hands taps on a `.largeTitle` toolbar item (a title, a button, a menu) back to it.
///
/// Over a `List`, UIKit moves the large title into the list's collection view, above the list's
/// frame (the list starts under the bar). SwiftUI only gives the list the touches inside its own
/// frame, so the title, "+" and bar switcher took no taps there (#176). This view sits over the
/// bar's area and forwards a touch to the title item; anything else falls through, as if it
/// weren't there. It does the same for VoiceOver. A control in the item gets at least a 44 pt target (the bar line's meta-size
/// "Home ⌄"), without changing the layout.
struct LargeTitleTouches: UIViewRepresentable {
  func makeUIView(context: Context) -> ForwardingView { ForwardingView() }
  func updateUIView(_ uiView: ForwardingView, context: Context) {}

  final class ForwardingView: UIView {
    static let minimumTarget: CGFloat = 44
    private weak var list: UICollectionView?

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
      guard let title = largeTitle else { return nil }
      let hit = title.hitTest(convert(point, to: title), with: event)
      if let hit, hit is UIControl || hit.superview is UIControl { return hit }
      return nearbyControl(in: title, at: convert(point, to: nil)) ?? hit
    }

    /// The control whose target, grown to the minimum size, holds the point; the closest one.
    private func nearbyControl(in root: UIView, at point: CGPoint) -> UIControl? {
      var best: (control: UIControl, distance: CGFloat)?
      func visit(_ view: UIView) {
        if let control = view as? UIControl, !control.isHidden, control.isUserInteractionEnabled {
          let frame = control.convert(control.bounds, to: nil)
          let grow = { (side: CGFloat) in max(0, (Self.minimumTarget - side) / 2) }
          if frame.insetBy(dx: -grow(frame.width), dy: -grow(frame.height)).contains(point) {
            let distance = hypot(point.x - frame.midX, point.y - frame.midY)
            if distance < best?.distance ?? .infinity { best = (control, distance) }
          }
          return
        }
        view.subviews.forEach(visit)
      }
      visit(root)
      return best?.control
    }

    private static func isLargeTitle(_ view: UIView) -> Bool {
      String(describing: type(of: view)).contains("LargeTitle")
    }

    /// The title item, while it shows.
    private var largeTitle: UIView? {
      (list ?? findList())?.subviews.first { Self.isLargeTitle($0) && !$0.isHidden }
    }

    /// The list leaves the title out of its accessibility elements too, so VoiceOver couldn't
    /// reach the title, "+" and bar switcher (#187). This view stands in for it, first on the page.
    override var accessibilityElements: [Any]? {
      get {
        guard let title = largeTitle, bounds.intersects(title.convert(title.bounds, to: self))
        else { return [] }
        return [title]
      }
      set {}
    }

    /// The nearest collection view: this page's list.
    private func findList() -> UICollectionView? {
      func search(_ view: UIView) -> UICollectionView? {
        if let list = view as? UICollectionView { return list }
        for subview in view.subviews where subview !== self {
          if let list = search(subview) { return list }
        }
        return nil
      }
      var ancestor = superview
      while let view = ancestor {
        if let found = search(view) {
          list = found
          return found
        }
        ancestor = view.superview
      }
      return nil
    }
  }
}
