import MakeItKit
import RecipeKit
import SwiftUI

/// What a list opens, and where: a push on a phone, the page beside the list with room for both.
///
/// Lives with the tab, above the two layouts, so opening or closing iPhone Duo (or resizing an
/// iPad window) keeps the open page, the drink being made, a recipe being edited and the servings.
@MainActor
@Observable
final class DetailPane {
  var path = NavigationPath()
  /// The list and the page are side by side.
  fileprivate(set) var isSplit = false
  /// Keeps the title's button off iPhone Duo's crease, where the list's own margin is under the page.
  fileprivate(set) var titleInset: CGFloat = 0
  /// Lines the title up with the list when iPhone Duo's bar stands on the leading side (closed, on
  /// its side): the title's own margin is gone there.
  fileprivate(set) var titleLeading: CGFloat = 0
  /// How far the list's title moves down to clear the top edge: a closed iPhone Duo keeps its
  /// clock at the side, so nothing else holds the title off it.
  fileprivate(set) var titleDrop: CGFloat = 0
  /// The recipe or bottle last shown, for the list's highlight.
  var shown: AnyHashable?
  var making: MakeRequest?
  var editing: RecipeDraft?
  var servings: [RecipeID: Int] = [:]

  struct MakeRequest: Identifiable {
    let recipe: Recipe
    let servings: Int
    let volumeUnit: VolumeUnit
    var id: RecipeID { recipe.id }
  }

  /// Replaces the page beside the list. No push: the list is the way back.
  func open(_ value: some Hashable & Identifiable) {
    shown = AnyHashable(value.id)
    var path = NavigationPath()
    path.append(value)
    replace(path)
  }

  /// Back to what the column shows on its own.
  func closePage() { replace(NavigationPath()) }

  private func replace(_ path: NavigationPath) {
    var transaction = Transaction()
    transaction.disablesAnimations = true
    withTransaction(transaction) { self.path = path }
  }
}

extension EnvironmentValues {
  /// Set on a list with its page beside it: links open there instead of pushing.
  @Entry var opensInPane: DetailPane? = nil
  /// The pane this page belongs to, if any.
  @Entry var detailPane: DetailPane? = nil
}

/// A list and what it opens. One navigation stack on a phone, exactly as before; with room, the
/// list keeps its column and the page opens beside it (`placeholder` until you pick something).
struct ListDetail<Root: View, Placeholder: View>: View {
  let pane: DetailPane
  @ViewBuilder let root: () -> Root
  /// What the page column shows before anything is opened. Never pushed on a phone.
  @ViewBuilder let placeholder: () -> Placeholder
  @Environment(\.horizontalSizeClass) private var widthClass

  /// Room for a list and a phone-sized page.
  static var minimumWidth: CGFloat { 740 }

  /// The list's column, or `nil` for one stack.
  static func columns(
    width: CGFloat, isRegular: Bool, crease: Crease?
  ) -> (list: CGFloat, gap: CGFloat)? {
    guard isRegular, width >= minimumWidth else { return nil }
    if let crease, crease.isVertical, crease.frame.minX >= Spread.minimumPage {
      return (crease.frame.minX, crease.frame.width)
    }
    return (min(400, max(330, (width * 0.36).rounded())), 0)
  }

  var body: some View {
    @Bindable var pane = pane
    GeometryReader { proxy in
      let columns = Self.columns(
        width: proxy.size.width, isRegular: widthClass == .regular, crease: proxy.crease)
      HStack(spacing: columns?.gap ?? 0) {
        // Always the first child, so the list keeps its scroll position and filters.
        NavigationStack(path: columns == nil ? $pane.path : .constant(NavigationPath())) {
          root()
            .environment(\.opensInPane, columns == nil ? nil : pane)
            .environment(\.titleDrop, pane.titleDrop)
            .environment(\.fadesChipRows, columns != nil || proxy.safeAreaInsets.trailing > 0)
        }
        // An open iPhone Duo's bar stands at the far edge of the page beside this one, but the
        // system insets every navigation stack for it. So the list's is that much wider, the
        // inset tucked under the page, and what you see and touch ends at the crease.
        .frame(width: columns.map { $0.list + proxy.safeAreaInsets.trailing })
        .frame(width: columns?.list, alignment: .leading)
        if columns != nil {
          NavigationStack(path: $pane.path) { placeholder() }
            .environment(\.isDetailRoot, pane.path.count <= 1)
            .overlay(alignment: .leading) {
              Rectangle().fill(Color.hairline).frame(width: 0.5).ignoresSafeArea()
            }
            .transition(.identity)
        }
      }
      .onChange(of: columns != nil, initial: true) { _, isSplit in pane.isSplit = isSplit }
      .onChange(
        of: widthClass == .compact && proxy.safeAreaInsets.top < Theme.Space.m
          && proxy.size.height > proxy.size.width, initial: true
      ) {
        pane.titleDrop = $1 ? Theme.Space.l : 0
      }
      .onChange(of: columns == nil && proxy.safeAreaInsets.leading > 0, initial: true) {
        pane.titleLeading = $1 ? Theme.Space.gutter : 0
      }
      .onChange(of: columns != nil && proxy.safeAreaInsets.trailing > 0, initial: true) {
        pane.titleInset = $1 ? Theme.Space.m : 0
      }
    }
    .environment(\.detailPane, pane)
    .fullScreenCover(item: $pane.making) { request in
      MakeItView(
        recipe: request.recipe, servings: request.servings, volumeUnit: request.volumeUnit,
        center: .shared,
        gathering: MakeItCenter.shared.session.map {
          $0.recipeID != request.recipe.id || $0.isFinished
        } ?? true
      )
      .lowLightTheme()
    }
    .sheet(item: $pane.editing) { draft in
      RecipeEditorView(draft: draft) { saved in
        if case .remix = draft.mode { pane.path.append(saved) }
      }
      .lowLightTheme()
    }
  }
}

extension EnvironmentValues {
  /// The page the list opened: the list beside it is the way back, so it has no back button.
  @Entry var isDetailRoot = false
  /// `DetailPane.titleDrop`, for the list under the title.
  @Entry var titleDrop: CGFloat = 0
  /// The list ends inside the display (at the page beside it, at iPhone Duo's bar), not at its
  /// edge: rows that scroll sideways fade out there instead of being cut.
  @Entry var fadesChipRows = false
}

extension View {
  /// For a row that scrolls sideways in a list: see `fadesChipRows`.
  func fadesAtListEdge() -> some View { modifier(ListEdgeFade()) }

  /// Sets `fadesChipRows` for a whole page while iPhone Duo's bar stands at its trailing side.
  func fadesChipRowsAtBar() -> some View { modifier(BarEdge()) }
}

private struct BarEdge: ViewModifier {
  @State private var isAtTrailing = false

  func body(content: Content) -> some View {
    content
      .environment(\.fadesChipRows, isAtTrailing)
      .onGeometryChange(for: Bool.self) {
        $0.safeAreaInsets.trailing > 0
      } action: {
        isAtTrailing = $0
      }
  }
}

private struct ListEdgeFade: ViewModifier {
  @Environment(\.fadesChipRows) private var isOn

  func body(content: Content) -> some View {
    content.mask {
      HStack(spacing: 0) {
        Color.black
        LinearGradient(
          colors: [.black, .black.opacity(isOn ? 0 : 1)], startPoint: .leading,
          endPoint: .trailing
        )
        .frame(width: 32)
      }
      // The mask is for the trailing edge only: glass and shadows above and below stay whole.
      .padding(.vertical, -Theme.Space.l)
    }
  }
}
