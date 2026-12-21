import SwiftUI

enum CardZoom {
  static func sourceID<ID: Equatable>(matching id: ID, sourceID: ID?, reduceMotion: Bool) -> ID? {
    guard !reduceMotion, sourceID == id else { return nil }
    return sourceID
  }
}

private struct CardRoute<Value: Hashable & Identifiable>: Hashable {
  let value: Value
  let sourceID: Value.ID
  let namespace: Namespace.ID
}

/// Opens `value` with the system zoom transition (`.navigationTransition(.zoom)`) from the view
/// marked `.matchedTransitionSource(id: value.id, in: namespace)`: the drink's (or bottle's)
/// picture, not the whole row, so the page grows out of the picture. The namespace travels with
/// the route, so a page pushed from another page zooms from that page's picture.
struct CardNavigationLink<Value: Hashable & Identifiable, Label: View>: View {
  let value: Value
  let namespace: Namespace.ID
  @ViewBuilder let label: () -> Label
  @Environment(\.opensInPane) private var pane

  var body: some View {
    if let pane {
      // The page is beside the list: nothing to zoom from, it just changes.
      Button {
        pane.open(value)
      } label: {
        label()
      }
      .buttonStyle(.plain)
      .accessibilityAddTraits(pane.shown == AnyHashable(value.id) ? .isSelected : [])
    } else {
      NavigationLink(value: CardRoute(value: value, sourceID: value.id, namespace: namespace)) {
        label()
      }
      // No chevron in a List row: the row is the affordance.
      .navigationLinkIndicatorVisibility(.hidden)
    }
  }
}

extension View {
  /// Marks a recipe card as where its page zooms from: the card is all picture, so the zoom
  /// starts from the whole card, rounded as the card is.
  func cardZoomSource<ID: Hashable>(_ id: ID, in namespace: Namespace.ID) -> some View {
    matchedTransitionSource(id: id, in: namespace) {
      $0.clipShape(.rect(cornerRadius: Theme.Radius.compactCard))
    }
  }

  /// The stack's root must show its navigation bar (a title, at least): with a hidden or empty
  /// root bar, a back-swipe cancelled halfway through the zoom leaves the pushed page without
  /// its bar and back button (#137). Put a custom title in `ToolbarItem(placement: .largeTitle)`.
  func cardNavigationDestination<Value: Hashable & Identifiable, Detail: View>(
    for value: Value.Type, @ViewBuilder detail: @escaping (Value) -> Detail
  ) -> some View {
    navigationDestination(for: value) {
      CardDestination(value: $0, route: nil, detail: detail($0))
    }
    .navigationDestination(for: CardRoute<Value>.self) {
      CardDestination(value: $0.value, route: $0, detail: detail($0.value))
    }
  }
}

private struct CardDestination<Value: Hashable & Identifiable, Detail: View>: View {
  let value: Value
  let route: CardRoute<Value>?
  let detail: Detail
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.detailPane) private var pane
  @Environment(\.isDetailRoot) private var isDetailRoot

  var body: some View {
    page
      // Another drink in the same place is another page: it starts at the top, for one.
      .id(value.id)
      .navigationBarBackButtonHidden(isDetailRoot)
      .onAppear { pane?.shown = AnyHashable(value.id) }
      // One page replacing another needn't appear again.
      .onChange(of: value.id) { pane?.shown = AnyHashable($1) }
  }

  @ViewBuilder private var page: some View {
    if let sourceID = CardZoom.sourceID(
      matching: value.id, sourceID: route?.sourceID, reduceMotion: reduceMotion),
      let namespace = route?.namespace
    {
      detail.navigationTransition(.zoom(sourceID: sourceID, in: namespace))
    } else {
      detail
    }
  }
}
