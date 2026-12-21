import SwiftUI

/// One ingredient line: name on the left, NY quantity in tungsten with its unit on the right.
/// Quantities use tabular figures so a column of rows lines up.
public struct IngredientRow: View {
  /// How My Bar covers the line: a short text, optionally led by an SF Symbol ("⇄ Bourbon"), and
  /// what VoiceOver reads instead ("Use Bourbon instead").
  public struct Status: Hashable, Sendable {
    public var text: String
    public var symbol: String?
    public var spoken: String

    public init(_ text: String, symbol: String? = nil, spoken: String? = nil) {
      self.text = text
      self.symbol = symbol
      self.spoken = spoken ?? text
    }
  }

  let name: String
  let quantity: String
  let unit: String?
  var note: String?
  var isMissing: Bool
  var status: Status?
  var showsDivider: Bool

  /// - Parameters:
  ///   - quantity: already formatted ("60", "½", "2 dashes" → quantity "2", unit "dashes").
  ///   - note: optional detail under the name ("London dry").
  ///   - isMissing: the user doesn't have it in My Bar: dimmed, with a marker.
  ///   - status: how My Bar covers it ("Squeeze the limes", "⇄ Bourbon"), shown after the note.
  ///     Replaces the missing marker's text when given.
  public init(
    _ name: String, quantity: String, unit: String? = nil, note: String? = nil,
    isMissing: Bool = false, status: Status? = nil, showsDivider: Bool = true
  ) {
    self.name = name
    self.quantity = quantity
    self.unit = unit
    self.note = note
    self.isMissing = isMissing
    self.status = status
    self.showsDivider = showsDivider
  }

  public var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.m) {
      VStack(alignment: .leading, spacing: Theme.Space.xxs) {
        Text(name)
          .textStyle(.ingredient)
          .foregroundStyle(isMissing ? Color.textSecondary : Color.textPrimary)
        if let status = status ?? (isMissing ? Status("Not in your bar") : nil) {
          let lead = note.map { Text("\($0) · ") } ?? Text("")
          let symbol =
            status.symbol.map { Text("\(Text.inlineSymbol($0, accent: true)) ") } ?? Text("")
          Text("\(lead)\(symbol)\(status.text)")
            .textStyle(.meta).foregroundStyle(.textSecondary)
            .accessibilityLabel([note, status.spoken].compactMap { $0 }.joined(separator: ", "))
        } else if let note {
          Text(note).textStyle(.meta).foregroundStyle(.textSecondary)
        }
      }
      Spacer(minLength: Theme.Space.s)
      HStack(alignment: .firstTextBaseline, spacing: 3) {
        Text(quantity)
          .textStyle(.quantity)
          .foregroundStyle(.accent)
          .contentTransition(.numericText())
        if let unit {
          Text(unit).textStyle(.unit).foregroundStyle(.textTertiary)
        }
      }
      .anchorPreference(key: AmountBounds.self, value: .bounds) { $0 }
      .layoutPriority(1)
    }
    .padding(.vertical, Theme.Space.m)
    .overlay(alignment: .bottom) {
      if showsDivider {
        Rectangle().fill(Color.hairline).frame(height: 0.5)
      }
    }
    .accessibilityElement(children: .combine)
  }
}

/// Where a row's amount is, for `onAmountTap`.
private struct AmountBounds: PreferenceKey {
  static let defaultValue: Anchor<CGRect>? = nil
  static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
    value = value ?? nextValue()
  }
}

extension View {
  /// Makes the amount of an `IngredientRow` in this view a button of its own, over whatever the
  /// row does. VoiceOver keeps the row as one element and gets `name` as an action on it.
  func onAmountTap(
    _ name: String, isEnabled: Bool, perform action: @escaping () -> Void
  ) -> some View {
    accessibilityActions {
      if isEnabled { Button(name, action: action) }
    }
    .overlayPreferenceValue(AmountBounds.self) { anchor in
      if isEnabled, let anchor {
        GeometryReader { proxy in
          let amount = proxy[anchor]
          // A fingertip's worth, within the row so it can't take the next row's taps.
          let width = max(44, amount.width + Theme.Space.l)
          Button(action: action) { Color.clear.contentShape(.rect) }
            .buttonStyle(.plain)
            .frame(width: width, height: proxy.size.height)
            .position(x: amount.midX, y: proxy.size.height / 2)
        }
        .accessibilityHidden(true)
      }
    }
  }
}

/// One method step: a tungsten numeral the size of the ingredient quantities, then the instruction in large SF, sized to be read from
/// a phone propped on the back bar.
public struct MethodStepRow<Content: View>: View {
  let number: Int
  let spoken: String
  var showsDivider = true
  let content: Content

  /// - Parameters:
  ///   - spoken: the step in plain words, for VoiceOver.
  ///   - content: the step's text; it's set in `TextStyle.step` unless it picks its own fonts
  ///     (the recipe's inline quantities do).
  public init(
    number: Int, spoken: String, showsDivider: Bool = true, @ViewBuilder content: () -> Content
  ) {
    self.number = number
    self.spoken = spoken
    self.showsDivider = showsDivider
    self.content = content()
  }

  public var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.m) {
      Text("\(number)")
        .textStyle(.quantity)
        .foregroundStyle(.accent)
        .frame(minWidth: 20, alignment: .leading)
      content
        .textStyle(.step)
        .foregroundStyle(.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.vertical, Theme.Space.l)
    .overlay(alignment: .bottom) {
      if showsDivider {
        Rectangle().fill(Color.hairline).frame(height: 0.5)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Step \(number). \(spoken)")
  }
}

extension MethodStepRow where Content == Text {
  public init(number: Int, text: String, showsDivider: Bool = true) {
    self.init(number: number, spoken: text, showsDivider: showsDivider) { Text(text) }
  }
}

/// Section title: optional tungsten eyebrow, NY title, optional trailing text button.
public struct SectionHeader: View {
  let title: String
  var eyebrow: String?
  var detail: String?
  var actionTitle: String?
  var action: (() -> Void)?

  /// - Parameter detail: a count or note on the title's line, after it ("14", "4 in your bar").
  public init(
    _ title: String, eyebrow: String? = nil, detail: String? = nil, actionTitle: String? = nil,
    action: (() -> Void)? = nil
  ) {
    self.title = title
    self.eyebrow = eyebrow
    self.detail = detail
    self.actionTitle = actionTitle
    self.action = action
  }

  public var body: some View {
    HStack(alignment: .lastTextBaseline) {
      VStack(alignment: .leading, spacing: Theme.Space.xs) {
        if let eyebrow {
          Text(eyebrow).textStyle(.eyebrow).foregroundStyle(.accent)
        }
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
          Text(title).textStyle(.title2).foregroundStyle(.textPrimary)
          if let detail {
            Text(detail)
              .textStyle(.meta)
              .foregroundStyle(.textSecondary)
              .contentTransition(.numericText())
          }
        }
      }
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isHeader)
      Spacer(minLength: Theme.Space.m)
      if let actionTitle, let action {
        Button(action: action) {
          HStack(spacing: 2) {
            Text(actionTitle)
            Image(systemName: "chevron.right").imageScale(.small)
          }
          .textStyle(.label)
          .foregroundStyle(.textSecondary)
        }
        .buttonStyle(.plain)
      }
    }
  }
}

/// Empty and no-results state: a tungsten symbol in a soft lamp glow, NY title, SF message,
/// optional secondary action.
public struct EmptyState: View {
  let systemImage: String
  let title: String
  let message: String
  var actionTitle: String?
  var action: (() -> Void)?

  public init(
    _ title: String, systemImage: String, message: String, actionTitle: String? = nil,
    action: (() -> Void)? = nil
  ) {
    self.title = title
    self.systemImage = systemImage
    self.message = message
    self.actionTitle = actionTitle
    self.action = action
  }

  public var body: some View {
    VStack(spacing: Theme.Space.l) {
      Image(systemName: systemImage)
        .font(.system(size: 44, weight: .light))
        .foregroundStyle(.accent)
        .frame(width: 120, height: 120)
        .background {
          RadialGradient(
            colors: [Color.accent.opacity(0.18), .clear], center: .center, startRadius: 0,
            endRadius: 60)
        }
        .accessibilityHidden(true)
      VStack(spacing: Theme.Space.s) {
        Text(title).textStyle(.title2).foregroundStyle(.textPrimary)
        Text(message).textStyle(.body).foregroundStyle(.textSecondary)
      }
      .multilineTextAlignment(.center)
      if let actionTitle, let action {
        Button(actionTitle, action: action)
          .buttonStyle(.secondaryAction)
          .padding(.top, Theme.Space.xs)
      }
    }
    .padding(.horizontal, Theme.Space.xxxl)
    .frame(maxWidth: .infinity)
  }
}

extension Text {
  /// An SF Symbol set inline in small text, like a glyph: about the x-height of the caption around
  /// it, regular weight, on the baseline; tungsten when `accent`, else the surrounding colour.
  public static func inlineSymbol(_ name: String, accent: Bool = false) -> Text {
    let symbol = Text(Image(systemName: name)).font(.system(.caption2, weight: .regular))
    return accent ? symbol.foregroundStyle(Color.accent) : symbol
  }
}
