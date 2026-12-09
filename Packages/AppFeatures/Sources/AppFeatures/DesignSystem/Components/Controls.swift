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
      HStack(spacing: Theme.Space.xs + 2) {
        if let systemImage {
          Image(systemName: systemImage).imageScale(.small)
        }
        Text(title)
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
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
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
    ScrollView(.horizontal) {
      GlassEffectContainer(spacing: Theme.Space.s) {
        HStack(spacing: Theme.Space.s) {
          ForEach(items, id: \.self) { item in
            TagChip(title(item), isSelected: selection == item) {
              withAnimation(Theme.Motion.snappy) {
                selection = selection == item ? nil : item
              }
            }
          }
        }
        .padding(.horizontal, Theme.Space.gutter)
      }
    }
    .scrollIndicators(.hidden)
  }
}

/// Servings stepper: "− 2 drinks +" in a glass capsule.
public struct ServingsStepper: View {
  @Binding var count: Int
  let range: ClosedRange<Int>
  let unit: (Int) -> String

  public init(
    count: Binding<Int>, in range: ClosedRange<Int> = 1...12,
    unit: @escaping (Int) -> String = { $0 == 1 ? "drink" : "drinks" }
  ) {
    _count = count
    self.range = range
    self.unit = unit
  }

  public var body: some View {
    HStack(spacing: 0) {
      stepButton("minus", label: "Fewer", enabled: count > range.lowerBound) { count -= 1 }
      Text("\(count) \(unit(count))")
        .textStyle(.label)
        .monospacedDigit()
        .contentTransition(.numericText(value: Double(count)))
        .padding(.horizontal, Theme.Space.xs)
      stepButton("plus", label: "More", enabled: count < range.upperBound) { count += 1 }
    }
    .padding(.horizontal, Theme.Space.xs)
    .frame(minHeight: Theme.Size.control)
    .glassControl()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Servings")
    .accessibilityValue("\(count) \(unit(count))")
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
      withAnimation(Theme.Motion.snappy) { action() }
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

  public init(_ options: [(value: Value, title: String)], selection: Binding<Value>) {
    self.options = options
    _selection = selection
  }

  public var body: some View {
    HStack(spacing: 0) {
      ForEach(options, id: \.value) { option in
        let isOn = option.value == selection
        Button {
          withAnimation(Theme.Motion.snappy) { selection = option.value }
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

  public init(text: Binding<String>, prompt: String = "Search drinks, spirits, moods") {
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
