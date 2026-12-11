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

struct CardNavigationLink<Value: Hashable & Identifiable, Label: View>: View {
  let value: Value
  let namespace: Namespace.ID
  /// Room above the card, as a fraction of its width, that the zoom counts as part of it. The
  /// zoom lines the top of the page up with the top of the card, so a page that starts its
  /// picture lower (under the navigation bar's buttons) asks for the same room here, and the
  /// card's picture grows straight into the page's instead of next to it. Invisible; doesn't
  /// change the layout or what can be tapped.
  var headroom: Double = 0
  @ViewBuilder let label: () -> Label
  @State private var width: CGFloat = 0

  var body: some View {
    let room = width * headroom
    NavigationLink(value: CardRoute(value: value, sourceID: value.id, namespace: namespace)) {
      label()
    }
    // No chevron in a List row: the card is the affordance.
    .navigationLinkIndicatorVisibility(.hidden)
    .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
    .padding(.top, room)
    .matchedTransitionSource(id: value.id, in: namespace)
    .padding(.top, -room)
  }
}

extension View {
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

  var body: some View {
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
