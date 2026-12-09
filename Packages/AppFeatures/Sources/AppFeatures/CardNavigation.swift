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
  @ViewBuilder let label: () -> Label

  var body: some View {
    NavigationLink(value: CardRoute(value: value, sourceID: value.id, namespace: namespace)) {
      label()
    }
    .matchedTransitionSource(id: value.id, in: namespace)
  }
}

extension View {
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
