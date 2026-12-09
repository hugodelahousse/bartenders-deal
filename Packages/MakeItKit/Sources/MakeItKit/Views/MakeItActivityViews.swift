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
  var stepText: String {
    session.currentStep.map { attributes.steps[$0] } ?? ""
  }
  /// "30 ml Gin · 30 ml Campari", or empty.
  var stepQuantities: String {
    guard let step = session.currentStep, attributes.quantities.indices.contains(step) else {
      return ""
    }
    return attributes.quantities[step]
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

/// Lock Screen / banner presentation: drink, step progress, the current step, back and Done.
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
        DoneButton(content: content, size: 52)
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
        } else {
          Text(content.progress).font(MakeItStyle.serif(17, .medium)).monospacedDigit()
        }
      }
      .foregroundStyle(MakeItStyle.accent)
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
          Text("Done").font(MakeItStyle.eyebrow).tracking(1.1).textCase(.uppercase)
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
              DoneButton(content: content, size: 44)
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

/// The current step, with what it pours underneath in tungsten.
struct StepText: View {
  let content: MakeItActivityContent
  let size: CGFloat
  let lines: Int

  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(content.stepText)
        .font(.system(size: size, weight: .medium))
        .lineLimit(content.stepQuantities.isEmpty ? lines : lines - 1)
        .minimumScaleFactor(0.85)
      if !content.stepQuantities.isEmpty {
        Text(content.stepQuantities)
          .font(.system(size: size - 3, weight: .semibold))
          .foregroundStyle(MakeItStyle.accent)
          .lineLimit(2)
          .minimumScaleFactor(0.8)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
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

/// Ember circle with a check: completes the step on screen.
struct DoneButton: View {
  let content: MakeItActivityContent
  let size: CGFloat

  var body: some View {
    Button(intent: content.completeIntent) {
      Image(systemName: "checkmark")
        .font(.system(size: size * 0.4, weight: .bold))
        .foregroundStyle(MakeItStyle.onAction)
        .frame(width: size, height: size)
        .background(Circle().fill(MakeItStyle.action))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(content.isLastStep ? "Finish" : "Done")
    .accessibilityIdentifier("makeit.activity.done")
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
