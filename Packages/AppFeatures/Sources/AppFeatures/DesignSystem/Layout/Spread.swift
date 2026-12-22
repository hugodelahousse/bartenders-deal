import SwiftUI

/// How a page uses a space with room for two: side by side, one above the other, or not at all.
///
/// iPhone Duo decides first: whatever its pose, the two halves meet at the crease, so no text or
/// button sits on it. Opened as a book that's two columns; stood on its crease it's two rows, the
/// upper one upright and the lower one flat on the counter. Elsewhere (iPad, any window size) it's
/// the room there is.
///
/// It only looks at the space it's given, never at the device: a narrow iPad window, or one half
/// of a split screen, gets the phone's page.
enum Spread: Equatable {
  case single
  /// Leading page `first` points wide, then `gap` (the bent part of the display), then the rest.
  case columns(first: CGFloat, gap: CGFloat)
  /// Top page `first` points tall, then `gap`, then the rest.
  case rows(first: CGFloat, gap: CGFloat)

  /// Narrower than this, one page reads better than two.
  static let minimumWidth: CGFloat = 640
  /// In a space shorter than `shortHeight` (a closed iPhone Duo on its side), stacking a drink over
  /// its recipe leaves the recipe off screen: two pages from this width.
  static let minimumShortWidth: CGFloat = 540
  static let shortHeight: CGFloat = 480
  /// Two columns only suit a space this much wider than tall. In a taller one the first column is
  /// mostly empty; those pages lay themselves out across the whole width instead.
  static let columnsAspect: CGFloat = 1.2
  /// A crease closer to an edge than this leaves no page there.
  static let minimumPage: CGFloat = 260

  /// - Parameters:
  ///   - fraction: the first page's share when no crease decides.
  ///   - stacksWhenTall: a tall space becomes two rows (make mode) instead of two columns.
  init(
    size: CGSize, crease: Crease?, fraction: CGFloat = 0.44, stacksWhenTall: Bool = false
  ) {
    if let crease {
      let (start, end, length) =
        crease.isVertical
        ? (crease.frame.minX, crease.frame.maxX, size.width)
        : (crease.frame.minY, crease.frame.maxY, size.height)
      if start >= Self.minimumPage, length - end >= Self.minimumPage {
        self =
          crease.isVertical
          ? .columns(first: start, gap: end - start) : .rows(first: start, gap: end - start)
        return
      }
    }
    let isShort = size.height < Self.shortHeight
    if size.width < (isShort ? Self.minimumShortWidth : Self.minimumWidth) {
      self = .single
    } else if stacksWhenTall, size.height > size.width {
      self = .rows(first: (size.height * fraction).rounded(), gap: 0)
    } else if stacksWhenTall || size.width >= size.height * Self.columnsAspect {
      self = .columns(first: (size.width * fraction).rounded(), gap: 0)
    } else {
      self = .single
    }
  }
}

/// iPhone Duo's fold, in the coordinates of the view that asked.
struct Crease: Equatable {
  var frame: CGRect
  /// Runs top to bottom (the phone open as a book).
  var isVertical: Bool
}

extension GeometryProxy {
  /// The page's size as if no keyboard were up, so typing a note doesn't rearrange the page.
  var pageSize: CGSize {
    let keyboard = safeAreaInsets.bottom > 160 ? safeAreaInsets.bottom : 0
    return CGSize(width: size.width, height: size.height + keyboard)
  }

  /// Where the display folds, if it folds in this view: the bent strip while it's part way open,
  /// the line in the middle of it once it's flat (nothing to keep clear of, but still where two
  /// pages should meet, so they don't jump as you open it).
  var crease: Crease? {
    guard #available(iOS 27.1, *),
      let region = reservedRegions(kind: .division, options: .includeInactive).first
    else { return nil }
    let frame = region.frame
    let isVertical = frame.height > frame.width
    guard !region.isActive else { return Crease(frame: frame, isVertical: isVertical) }
    let line =
      isVertical
      ? CGRect(x: frame.midX, y: frame.minY, width: 0, height: frame.height)
      : CGRect(x: frame.minX, y: frame.midY, width: frame.width, height: 0)
    return Crease(frame: line, isVertical: isVertical)
  }
}

/// Two pages laid out by a `Spread`; with `.single`, only the second (the caller shows its phone
/// page instead).
struct SpreadView<First: View, Second: View>: View {
  let spread: Spread
  @ViewBuilder let first: () -> First
  @ViewBuilder let second: () -> Second

  var body: some View {
    switch spread {
    case .single:
      second()
    case .columns(let width, let gap):
      HStack(spacing: gap) {
        first().frame(width: width).frame(maxHeight: .infinity)
        second().frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    case .rows(let height, let gap):
      VStack(spacing: gap) {
        first().frame(height: height).frame(maxWidth: .infinity)
        second().frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
  }
}

extension View {
  /// Keeps a line of text or a button at a comfortable measure on wide screens, centred.
  func readableWidth(_ width: CGFloat = Theme.Size.readableWidth) -> some View {
    frame(maxWidth: width).frame(maxWidth: .infinity)
  }

  /// The same for a list or a form: its rows stay at a comfortable width in the middle of a wide
  /// page, which still scrolls from edge to edge.
  func readableRows(_ width: CGFloat = 640) -> some View { modifier(ReadableRows(width: width)) }
}

private struct ReadableRows: ViewModifier {
  let width: CGFloat
  @State private var margin: CGFloat = 0

  func body(content: Content) -> some View {
    content
      // Not content margins: a plain list's section headers ignore those.
      .safeAreaPadding(.horizontal, margin)
      .onGeometryChange(for: CGFloat.self) { [width] proxy in
        let margin = ((proxy.size.width - width) / 2).rounded()
        return margin > Theme.Space.gutter ? margin : 0
      } action: {
        margin = $0
      }
  }
}
