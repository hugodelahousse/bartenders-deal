import AppIntents
import SwiftUI

/// What the Live Activity shows, derived from attributes + content state.
public struct MakeItActivityContent: Hashable, Sendable {
  public let attributes: MakeItActivityAttributes
  public let session: MakeItSession

  public init(
    _ attributes: MakeItActivityAttributes, _ state: MakeItActivityAttributes.ContentState
  ) {
    self.attributes = attributes
    session = attributes.session(state)
  }

  var stepCount: Int { session.stepCount }
  /// 1-based number of the step on screen (the last one once finished).
  var stepNumber: Int { min(session.completedSteps + 1, max(stepCount, 1)) }
  /// The step on screen; `nil` once finished.
  var step: MakeItActivityStep? {
    session.currentStep.flatMap {
      attributes.steps.indices.contains($0) ? attributes.steps[$0] : nil
    }
  }
  var progress: String { "\(stepNumber)/\(stepCount)" }
  var isFinished: Bool { session.isFinished }
  var canGoBack: Bool { session.completedSteps > 0 && !isFinished }
  var isLastStep: Bool { session.completedSteps == stepCount - 1 }

  var completeIntent: CompleteMakeItStepIntent {
    CompleteMakeItStepIntent(recipeID: attributes.recipeID, step: session.completedSteps)
  }
  var backIntent: PreviousMakeItStepIntent {
    PreviousMakeItStepIntent(recipeID: attributes.recipeID, step: session.completedSteps)
  }
}

/// Lock Screen / banner presentation: drink, step progress, the current step with its quantities
/// inline, back and Next (journey 3, `docs/user-journeys.md`).
/// Finished: a short "Cheers" card until the activity is dismissed.
public struct MakeItLockScreenView: View {
  let content: MakeItActivityContent

  public init(_ content: MakeItActivityContent) {
    self.content = content
  }

  public var body: some View {
    Group {
      if content.isFinished {
        CheersView(content: content)
      } else {
        steps
      }
    }
    .padding(16)
    .foregroundStyle(MakeItStyle.primary)
  }

  private var steps: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 10) {
        DrinkGlyphView(content.attributes.glyph).frame(width: 30, height: 30)
        VStack(alignment: .leading, spacing: 1) {
          Text(content.attributes.name)
            .font(MakeItStyle.serif(19, .medium))
            .lineLimit(1)
          Text("Step \(content.stepNumber) of \(content.stepCount)")
            .font(MakeItStyle.eyebrow)
            .tracking(1.1)
            .textCase(.uppercase)
            .foregroundStyle(MakeItStyle.accent)
        }
        Spacer(minLength: 8)
        BackButton(content: content)
      }
      StepProgressBar(content: content)
      HStack(alignment: .center, spacing: 12) {
        StepText(content: content, size: 17, lines: 3)
        NextButton(content: content, size: 52)
      }
    }
  }
}

/// Dynamic Island pieces. `MakeItLiveActivity` places them; routes render them in a mock island.
public enum MakeItIsland {
  public struct CompactLeading: View {
    let content: MakeItActivityContent
    public init(_ content: MakeItActivityContent) { self.content = content }
    public var body: some View {
      DrinkGlyphView(content.attributes.glyph).frame(width: 22, height: 22)
    }
  }

  public struct CompactTrailing: View {
    let content: MakeItActivityContent
    public init(_ content: MakeItActivityContent) { self.content = content }
    public var body: some View {
      Group {
        if content.isFinished {
          Image(systemName: "checkmark").font(.system(size: 14, weight: .bold))
        } else if let pour = content.step?.pour {
          PourNow(pour: pour)
        } else {
          Text(content.progress).font(MakeItStyle.serif(17, .medium)).monospacedDigit()
        }
      }
      .foregroundStyle(MakeItStyle.accent)
    }
  }

  /// What to pour now, in the compact island: "30 ml", "2 oz ×3".
  struct PourNow: View {
    let pour: MakeItActivityStep.Pour

    var body: some View {
      HStack(alignment: .firstTextBaseline, spacing: 2) {
        Text(pour.quantity).font(MakeItStyle.serif(17, .medium)).monospacedDigit()
        let rest = [pour.unit, pour.times > 1 ? "×\(pour.times)" : nil].compactMap { $0 }
        if !rest.isEmpty {
          Text(rest.joined(separator: " ")).font(.system(size: 12, weight: .semibold))
        }
      }
      .lineLimit(1)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(
        pour.times > 1
          ? Text("Pour \(pour.quantity) \(pour.unit ?? ""), \(pour.times) times")
          : Text("Pour \(pour.quantity) \(pour.unit ?? "")"))
    }
  }

  public struct Minimal: View {
    let content: MakeItActivityContent
    public init(_ content: MakeItActivityContent) { self.content = content }
    public var body: some View {
      ZStack {
        Circle().stroke(MakeItStyle.control, lineWidth: 2.5)
        Circle()
          .trim(
            from: 0, to: Double(content.session.completedSteps) / Double(max(content.stepCount, 1))
          )
          .stroke(MakeItStyle.accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
          .rotationEffect(.degrees(-90))
        DrinkGlyphView(content.attributes.glyph).padding(5)
      }
      .frame(width: 24, height: 24)
    }
  }

  public struct ExpandedLeading: View {
    let content: MakeItActivityContent
    public init(_ content: MakeItActivityContent) { self.content = content }
    public var body: some View {
      HStack(spacing: 8) {
        DrinkGlyphView(content.attributes.glyph).frame(width: 34, height: 34)
        Text(content.attributes.name)
          .font(MakeItStyle.serif(17, .medium))
          .lineLimit(1)
          .foregroundStyle(MakeItStyle.primary)
      }
      .padding(.leading, 4)
    }
  }

  public struct ExpandedTrailing: View {
    let content: MakeItActivityContent
    public init(_ content: MakeItActivityContent) { self.content = content }
    public var body: some View {
      Group {
        if content.isFinished {
          Text("Done", comment: "Live Activity: the drink is made")
            .font(MakeItStyle.eyebrow).tracking(1.1).textCase(.uppercase)
        } else {
          Text(content.progress).font(MakeItStyle.serif(22, .medium)).monospacedDigit()
        }
      }
      .foregroundStyle(MakeItStyle.accent)
      .frame(height: 34)
      .padding(.trailing, 4)
    }
  }

  public struct ExpandedBottom: View {
    let content: MakeItActivityContent
    public init(_ content: MakeItActivityContent) { self.content = content }
    public var body: some View {
      Group {
        if content.isFinished {
          Text("Cheers. Your \(content.attributes.name) is ready.")
            .font(MakeItStyle.serif(19))
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
          VStack(alignment: .leading, spacing: 10) {
            StepProgressBar(content: content)
            HStack(spacing: 10) {
              StepText(content: content, size: 16, lines: 3)
              BackButton(content: content)
              NextButton(content: content, size: 44)
            }
          }
        }
      }
      .foregroundStyle(MakeItStyle.primary)
      .padding(.horizontal, 4)
      .padding(.top, 4)
    }
  }
}

// MARK: - Parts

private struct CheersView: View {
  let content: MakeItActivityContent

  var body: some View {
    HStack(spacing: 14) {
      DrinkGlyphView(content.attributes.glyph).frame(width: 48, height: 48)
      VStack(alignment: .leading, spacing: 2) {
        Text("Cheers.")
          .font(MakeItStyle.serif(30, .medium))
          .foregroundStyle(MakeItStyle.accent)
        Text("Your \(content.attributes.name) is ready.")
          .font(.system(size: 15, weight: .medium))
          .foregroundStyle(MakeItStyle.secondary)
      }
      Spacer(minLength: 0)
    }
  }
}

/// The current step, its quantities inline in tungsten: "Pour in the 30 ml **gin**, …". The amount
/// is New York like the app's, a little larger than the words; the unit small and semibold.
struct StepText: View {
  let content: MakeItActivityContent
  let size: CGFloat
  let lines: Int

  var body: some View {
    Self.text(content.step?.runs ?? [], size: size)
      .font(.system(size: size, weight: .regular))
      .lineLimit(lines)
      .minimumScaleFactor(0.8)
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityLabel(content.step?.plain ?? "")
  }

  static func text(_ runs: [MakeItActivityStep.Run], size: CGFloat) -> Text {
    runs.reduce(Text(verbatim: "")) { text, run in
      guard run.isIngredient else { return Text("\(text)\(Text(verbatim: run.text))") }
      let label = Text(verbatim: run.text).fontWeight(.semibold)
      guard let quantity = run.quantity else { return Text("\(text)\(label)") }
      // No-break spaces keep "30 ml gin" on one line.
      let amount = Text(verbatim: quantity)
        .font(MakeItStyle.serif(size * 1.12, .medium))
        .foregroundStyle(MakeItStyle.accent)
      let unit = run.unit.map {
        Text(verbatim: "\u{202F}\($0)").font(.system(size: size * 0.72, weight: .semibold))
          .foregroundStyle(MakeItStyle.accent)
      }
      let noun = run.noun.map { Text(verbatim: "\u{00A0}\($0)").fontWeight(.semibold) }
      return Text(
        "\(text)\(amount)\(unit ?? Text(verbatim: ""))\(Text(verbatim: "\u{00A0}"))\(label)\(noun ?? Text(verbatim: ""))"
      )
    }
  }
}

/// One segment per step: done and current in tungsten, the rest dim.
struct StepProgressBar: View {
  let content: MakeItActivityContent

  var body: some View {
    HStack(spacing: 4) {
      ForEach(0..<content.stepCount, id: \.self) { index in
        Capsule()
          .fill(
            index < content.session.completedSteps
              ? MakeItStyle.accent
              : index == content.session.completedSteps
                ? MakeItStyle.accent.opacity(0.45) : MakeItStyle.control
          )
          .frame(height: 4)
      }
    }
    .accessibilityElement()
    .accessibilityLabel("Step \(content.stepNumber) of \(content.stepCount)")
  }
}

/// Ember circle with an arrow (a check on the last step): completes the step on screen.
struct NextButton: View {
  let content: MakeItActivityContent
  let size: CGFloat

  var body: some View {
    Button(intent: content.completeIntent) {
      Image(systemName: content.isLastStep ? "checkmark" : "arrow.right")
        .font(.system(size: size * 0.4, weight: .bold))
        .foregroundStyle(MakeItStyle.onAction)
        .frame(width: size, height: size)
        .background(Circle().fill(MakeItStyle.action))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(
      content.isLastStep
        ? Text("Finish", comment: "Live Activity button: complete the last step")
        : Text("Next step")
    )
    .accessibilityIdentifier("makeit.activity.next")
  }
}

/// Small dim circle with a back chevron; disabled on the first step.
struct BackButton: View {
  let content: MakeItActivityContent

  var body: some View {
    Button(intent: content.backIntent) {
      Image(systemName: "chevron.backward")
        .font(.system(size: 13, weight: .bold))
        .frame(width: 32, height: 32)
        .background(Circle().fill(MakeItStyle.control))
    }
    .buttonStyle(.plain)
    .foregroundStyle(MakeItStyle.primary)
    .disabled(!content.canGoBack)
    .opacity(content.canGoBack ? 1 : 0.35)
    .accessibilityLabel("Previous step")
  }
}
