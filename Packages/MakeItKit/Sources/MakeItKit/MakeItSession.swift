/// Progress through one drink's steps. A plain value: the app's `MakeItCenter` owns the live one,
/// and the Live Activity's content state carries `completedSteps` so either side can rebuild it.
///
/// Steps are completed in order. `completedSteps` is also the index of the current step; once it
/// reaches `stepCount` the drink is finished.
public struct MakeItSession: Codable, Hashable, Sendable {
  public let recipeID: String
  public let stepCount: Int
  public private(set) var completedSteps: Int

  public init(recipeID: String, stepCount: Int, completedSteps: Int = 0) {
    self.recipeID = recipeID
    self.stepCount = max(stepCount, 0)
    self.completedSteps = min(max(completedSteps, 0), self.stepCount)
  }

  /// Index of the step being made, `nil` once finished.
  public var currentStep: Int? { isFinished ? nil : completedSteps }
  public var isFinished: Bool { completedSteps >= stepCount }

  /// Completes the current step. With `step`, only if that is still the current step: a second
  /// tap on a Lock Screen button that already advanced (or an app and an activity racing) must
  /// not skip a step. Returns whether anything changed.
  @discardableResult
  public mutating func complete(step: Int? = nil) -> Bool {
    guard let current = currentStep, step == nil || step == current else { return false }
    completedSteps = current + 1
    return true
  }

  /// Goes back to the previous step (un-checks it). With `step`, only when `step` is the step on
  /// screen, for the same reason as `complete(step:)`.
  @discardableResult
  public mutating func undo(from step: Int? = nil) -> Bool {
    guard completedSteps > 0, step == nil || step == completedSteps else { return false }
    completedSteps -= 1
    return true
  }

  @discardableResult
  public mutating func apply(_ action: MakeItAction) -> Bool {
    switch action {
    case .complete(let step): complete(step: step)
    case .back(let step): undo(from: step)
    }
  }
}

/// What a button (in the app or on the Lock Screen) asks for. `step` is the step that button was
/// showing, so stale taps are ignored.
public enum MakeItAction: Hashable, Sendable {
  case complete(step: Int)
  case back(step: Int)
}
