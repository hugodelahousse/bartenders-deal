import SwiftUI

/// One ingredient line: name on the left, NY quantity in tungsten with its unit on the right.
/// Quantities use tabular figures so a column of rows lines up.
public struct IngredientRow: View {
  let name: String
  let quantity: String
  let unit: String?
  var note: String?
  var isMissing: Bool
  var status: String?
  var showsDivider: Bool

  /// - Parameters:
  ///   - quantity: already formatted ("60", "½", "2 dashes" → quantity "2", unit "dashes").
  ///   - note: optional detail under the name ("London dry").
  ///   - isMissing: the user doesn't have it in My Bar: dimmed, with a marker.
  ///   - status: how My Bar covers it ("Squeeze the limes", "Use Bourbon instead"), shown after
  ///     the note. Replaces the missing marker's text when given.
  public init(
    _ name: String, quantity: String, unit: String? = nil, note: String? = nil,
    isMissing: Bool = false, status: String? = nil, showsDivider: Bool = true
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
        if let detail = [note, status ?? (isMissing ? "Not in your bar" : nil)].compactMap({ $0 })
          .joined(separator: " · ").nilIfEmpty
        {
          Text(detail).textStyle(.meta).foregroundStyle(.textSecondary)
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

/// One method step: tungsten NY numeral, then the instruction in large SF, sized to be read from
/// a phone propped on the back bar.
public struct MethodStepRow: View {
  let number: Int
  let text: String
  var showsDivider = true

  public init(number: Int, text: String, showsDivider: Bool = true) {
    self.number = number
    self.text = text
    self.showsDivider = showsDivider
  }

  public var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.l) {
      Text("\(number)")
        .textStyle(.stepNumber)
        .foregroundStyle(.accent)
        .frame(minWidth: 28, alignment: .leading)
      Text(text)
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
    .accessibilityLabel("Step \(number). \(text)")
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

extension String {
  fileprivate var nilIfEmpty: String? { isEmpty ? nil : self }
}
