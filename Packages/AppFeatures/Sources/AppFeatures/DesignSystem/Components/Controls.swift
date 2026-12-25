import SwiftUI

/// Filter/tag chip. Glass when off, cream when on (cream, not ember: a row of selected chips
/// must not compete with the primary action).
public struct TagChip: View {
  let title: String
  var systemImage: String?
  let isSelected: Bool
  let action: () -> Void

  public init(
    _ title: String, systemImage: String? = nil, isSelected: Bool = false,
    action: @escaping () -> Void
  ) {
    self.title = title
    self.systemImage = systemImage
    self.isSelected = isSelected
    self.action = action
  }

  public var body: some View {
    Button(action: action) {
      ChipLabel(title: title, leadingSymbol: systemImage, isSelected: isSelected)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

/// A chip that opens a menu (a filter facet: "Spirit ⌄"). Same look as `TagChip`, with a
/// chevron; pass `isSelected` when the menu has a selection. Put toggles in the menu to make it
/// multi-select; it stays open while the user toggles.
public struct MenuChip<Content: View>: View {
  let title: String
  let isSelected: Bool
  let content: Content

  public init(_ title: String, isSelected: Bool = false, @ViewBuilder content: () -> Content) {
    self.title = title
    self.isSelected = isSelected
    self.content = content()
  }

  public var body: some View {
    Menu {
      content
    } label: {
      ChipLabel(title: title, trailingSymbol: "chevron.down", isSelected: isSelected)
    }
    .menuActionDismissBehavior(.disabled)
    .buttonStyle(.plain)
  }
}

private struct ChipLabel: View {
  let title: String
  var leadingSymbol: String?
  var trailingSymbol: String?
  let isSelected: Bool

  var body: some View {
    HStack(spacing: Theme.Space.xs + 2) {
      if let leadingSymbol {
        Image(systemName: leadingSymbol).imageScale(.small)
      }
      Text(title)
      if let trailingSymbol {
        Image(systemName: trailingSymbol).imageScale(.small)
      }
    }
    .textStyle(.label)
    .lineLimit(1)
    .foregroundStyle(isSelected ? Color.onSelection : Color.textPrimary)
    .padding(.horizontal, 15)
    .frame(minHeight: Theme.Size.control)
    .background {
      if isSelected { Capsule().fill(Color.selection) }
    }
    .glassControl()
    .contentShape(Capsule())
  }
}

/// Horizontally scrolling row of chips that bleeds to the screen edges.
public struct ChipBar<Item: Hashable>: View {
  let items: [Item]
  let title: (Item) -> String
  @Binding var selection: Item?

  public init(_ items: [Item], selection: Binding<Item?>, title: @escaping (Item) -> String) {
    self.items = items
    self.title = title
    _selection = selection
  }

  public var body: some View {
    ChipRow {
      ForEach(items, id: \.self) { item in
        TagChip(title(item), isSelected: selection == item) {
          withAnimation(Theme.Motion.snappy) {
            selection = selection == item ? nil : item
          }
        }
      }
    }
  }
}

/// Horizontally scrolling row of any chips (`TagChip`, `MenuChip`), inset by the gutter. Place
/// it edge to edge: it bleeds to the screen edges itself only if its container does.
public struct ChipRow<Content: View>: View {
  let content: Content

  public init(@ViewBuilder content: () -> Content) {
    self.content = content()
  }

  public var body: some View {
    ScrollView(.horizontal) {
      GlassEffectContainer(spacing: Theme.Space.s) {
        HStack(spacing: Theme.Space.s) { content }
          .padding(.horizontal, Theme.Space.gutter)
      }
    }
    .fadesAtListEdge()
    .scrollIndicators(.hidden)
  }
}

/// Servings stepper: "− 2 drinks +" in a glass capsule.
public struct ServingsStepper: View {
  @Binding var count: Int
  let range: ClosedRange<Int>
  /// The count with its noun, one localized string ("2 drinks").
  let text: (Int) -> String
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  public init(
    count: Binding<Int>, in range: ClosedRange<Int> = 1...12,
    text: @escaping (Int) -> String = {
      String(localized: "\($0) drinks", comment: "Servings stepper on a recipe: how many to make")
    }
  ) {
    _count = count
    self.range = range
    self.text = text
  }

  public var body: some View {
    HStack(spacing: 0) {
      stepButton(
        "minus", label: String(localized: "Fewer", comment: "Servings stepper: one drink less"),
        enabled: count > range.lowerBound
      ) { count -= 1 }
      Text(text(count))
        .textStyle(.label)
        .monospacedDigit()
        .contentTransition(.numericText(value: Double(count)))
        .padding(.horizontal, Theme.Space.xs)
      stepButton(
        "plus", label: String(localized: "More", comment: "Servings stepper: one drink more"),
        enabled: count < range.upperBound
      ) { count += 1 }
    }
    .padding(.horizontal, Theme.Space.xs)
    .frame(minHeight: Theme.Size.control)
    .glassControl()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Servings")
    .accessibilityValue(text(count))
    .accessibilityAdjustableAction { direction in
      switch direction {
      case .increment: if count < range.upperBound { count += 1 }
      case .decrement: if count > range.lowerBound { count -= 1 }
      @unknown default: break
      }
    }
  }

  private func stepButton(
    _ symbol: String, label: String, enabled: Bool, action: @escaping () -> Void
  ) -> some View {
    Button {
      withAnimation(Theme.Motion.unlessReduced(Theme.Motion.snappy, reduceMotion: reduceMotion)) {
        action()
      }
    } label: {
      Image(systemName: symbol)
        .font(.system(size: 17, weight: .semibold))
        .frame(width: 36, height: Theme.Size.control)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .foregroundStyle(enabled ? Color.textPrimary : Color.textTertiary)
    .disabled(!enabled)
    .accessibilityLabel(label)
  }
}

/// Two-to-four option segmented control (ml / oz). Selected segment is cream.
public struct SegmentedToggle<Value: Hashable>: View {
  let options: [(value: Value, title: String)]
  @Binding var selection: Value
  @Namespace private var namespace
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  public init(_ options: [(value: Value, title: String)], selection: Binding<Value>) {
    self.options = options
    _selection = selection
  }

  public var body: some View {
    HStack(spacing: 0) {
      ForEach(options, id: \.value) { option in
        let isOn = option.value == selection
        Button {
          withAnimation(Theme.Motion.unlessReduced(Theme.Motion.snappy, reduceMotion: reduceMotion))
          {
            selection = option.value
          }
        } label: {
          Text(option.title)
            .textStyle(.label)
            .foregroundStyle(isOn ? Color.onSelection : Color.textSecondary)
            .padding(.horizontal, 15)
            .frame(minHeight: Theme.Size.control - 6)
            .background {
              if isOn {
                Capsule().fill(Color.selection.opacity(0.92))
                  .matchedGeometryEffect(id: "selection", in: namespace)
              }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
      }
    }
    .padding(3)
    .glassControl()
  }
}

/// Search field: glass capsule, magnifier, clear button.
public struct SearchField: View {
  @Binding var text: String
  let prompt: String
  @FocusState private var focused: Bool

  public init(
    text: Binding<String>, prompt: String = String(localized: "Search drinks, spirits, moods")
  ) {
    _text = text
    self.prompt = prompt
  }

  public var body: some View {
    HStack(spacing: Theme.Space.s) {
      Image(systemName: "magnifyingglass")
        .font(.system(size: 17, weight: .semibold))
        .foregroundStyle(.textSecondary)
      TextField("", text: $text, prompt: Text(prompt).foregroundStyle(.textSecondary))
        .textStyle(.body)
        .foregroundStyle(.textPrimary)
        .focused($focused)
        .submitLabel(.search)
        .autocorrectionDisabled()
      if !text.isEmpty {
        Button {
          text = ""
        } label: {
          Image(systemName: "xmark.circle.fill")
            .font(.system(size: 17))
            .foregroundStyle(.textSecondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Clear search")
      }
    }
    .padding(.horizontal, Theme.Space.l)
    .frame(minHeight: Theme.Size.iconButton)
    .glassControl()
    .contentShape(Capsule())
    .onTapGesture { focused = true }
  }
}
