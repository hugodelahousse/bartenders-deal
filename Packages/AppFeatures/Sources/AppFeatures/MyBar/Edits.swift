import CatalogKit
import Foundation
import Observation
import SwiftUI

/// Undo for the one-tap edits that are easy to get wrong: a cart tapped by mistake, a bottle
/// added to (or taken out of) the bar, the bar emptied, the shopping list cleared or checked out.
///
/// Each edit records the shopping list and the current bar as they were, registers the way back
/// with the window's `UndoManager` (shake to undo, with redo) and shows a toast ("Added Aperol to
/// your list · Undo") for a few seconds. Undo puts both back together, so taking a bottle back
/// out of the bar also returns it to the list it left.
@MainActor
@Observable
final class Edits {
  /// The toast on screen: what was done, and its undo.
  struct Toast: Identifiable, Equatable {
    let id = UUID()
    let title: String
    nonisolated static func == (a: Toast, b: Toast) -> Bool { a.id == b.id }
  }

  /// The shopping list and one bar's contents, as they were.
  private struct State: Sendable {
    var list: ShoppingList.Snapshot
    var barID: Bar.ID
    var bar: Set<IngredientKey>
  }

  private let list: ShoppingList
  private let bars: BarStore
  /// The window's, when the view hierarchy has one (shake to undo); our own otherwise.
  @ObservationIgnored var undoManager: UndoManager? {
    didSet { if undoManager == nil { undoManager = fallback } }
  }
  @ObservationIgnored private let fallback = UndoManager()
  private(set) var toast: Toast?
  @ObservationIgnored private var hideTask: Task<Void, Never>?
  /// How long a toast stays.
  static let toastDuration: Duration = .seconds(4)

  init(list: ShoppingList, bars: BarStore) {
    self.list = list
    self.bars = bars
    undoManager = fallback
  }

  /// Makes `change` undoable as `title` ("Added Aperol to your list"). A change that changes
  /// nothing records nothing.
  func perform(_ title: String, _ change: () -> Void) {
    let before = state
    change()
    let after = state
    guard before.list != after.list || before.bar != after.bar || before.barID != after.barID
    else { return }
    register(title, back: before)
    show(title)
  }

  /// The toast's Undo: the last edit, if it's still the last thing on the undo stack.
  func undoLast() {
    guard let undoManager, undoManager.canUndo else { return }
    undoManager.undo()
    dismissToast()
  }

  func dismissToast() {
    hideTask?.cancel()
    toast = nil
  }

  private var state: State {
    let bar = bars.current
    return State(list: list.snapshot, barID: bar.id, bar: bar.ingredients)
  }

  /// Registers going back to `state`, and, when that runs, coming forward again (redo).
  private func register(_ title: String, back state: State) {
    guard let undoManager else { return }
    undoManager.registerUndo(withTarget: self) { edits in
      MainActor.assumeIsolated {
        let now = edits.state
        edits.restore(state)
        edits.register(title, back: now)
      }
    }
    undoManager.setActionName(title)
  }

  private func restore(_ state: State) {
    // Rows come back or leave, so the lists move.
    let motion = Theme.Motion.unlessReduced(
      Theme.Motion.standard, reduceMotion: UIAccessibility.isReduceMotionEnabled)
    withAnimation(motion) {
      list.restore(state.list)
      if bars.bars.contains(where: { $0.id == state.barID }) {
        bars.setIngredients(state.bar, of: state.barID)
      }
    }
  }

  private func show(_ title: String) {
    hideTask?.cancel()
    withAnimation(Theme.Motion.snappy) { toast = Toast(title: title) }
    AccessibilityNotification.Announcement(
      String(
        localized: "\(title). Undo available.",
        comment: "VoiceOver announcement after an undoable edit; what was done")
    ).post()
    hideTask = Task { [weak self] in
      try? await Task.sleep(for: Self.toastDuration)
      guard !Task.isCancelled else { return }
      withAnimation(Theme.Motion.standard) { self?.toast = nil }
    }
  }
}

extension EnvironmentValues {
  /// The app's undoable edits; `nil` in routes and previews that don't set it.
  @Entry var edits: Edits? = nil
}

extension Optional where Wrapped == Edits {
  /// Runs `change`, undoable as `title` when there's an `Edits` to record it.
  @MainActor func perform(_ title: String, _ change: () -> Void) {
    if let self { self.perform(title, change) } else { change() }
  }
}

/// The undo toast: a glass capsule above the tab bar saying what just happened, with Undo.
struct UndoToastView: View {
  let edits: Edits
  static let bottomClearance: CGFloat = 64
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    if let toast = edits.toast {
      // Sized to what it says, centred: a pill, not a banner.
      HStack(spacing: Theme.Space.m) {
        Text(toast.title)
          .textStyle(.label)
          .foregroundStyle(.textPrimary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
        Button {
          edits.undoLast()
        } label: {
          Label("Undo", systemImage: "arrow.uturn.backward")
            .textStyle(.label)
            .fontWeight(.semibold)
            .foregroundStyle(.accent)
            .padding(.horizontal, Theme.Space.m)
            .frame(minHeight: Theme.Size.control)
            .background(Capsule().fill(Color.accent.opacity(0.16)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("undo.toast.undo")
      }
      .padding(.leading, Theme.Space.l)
      .padding(.trailing, Theme.Space.xs)
      .padding(.vertical, Theme.Space.xs)
      .glassControl(in: Capsule())
      .padding(.horizontal, Theme.Space.gutter)
      // Above the tab bar (or a page's bottom bar), clear of titles and back buttons.
      .padding(.bottom, Self.bottomClearance)
      .id(toast.id)
      .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
      .gesture(
        DragGesture(minimumDistance: 10).onEnded { value in
          if value.translation.height > 0 { edits.dismissToast() }
        }
      )
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("undo.toast")
    }
  }
}
