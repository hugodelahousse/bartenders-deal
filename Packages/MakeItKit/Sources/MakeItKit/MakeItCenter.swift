import ActivityKit
import Foundation
import Observation

/// The one drink being made, shared by the in-app "Make it" screen and the Live Activity.
///
/// - The app calls `start`, `perform` and `end`; every change is mirrored to the activity.
/// - The activity's buttons run App Intents, which the system performs in the app's process; they
///   call `perform` on `shared`, so the screen updates too. If the process was relaunched just to
///   run the intent, `perform` first rebuilds the session from the running activity.
///
/// Activity calls are queued in order (`settle()` waits for them), so fast taps can't reorder
/// updates.
@MainActor @Observable
public final class MakeItCenter {
  public static let shared = MakeItCenter(client: LiveMakeItActivityClient())

  public private(set) var attributes: MakeItActivityAttributes?
  public private(set) var session: MakeItSession?

  @ObservationIgnored private let client: any MakeItActivityClient
  @ObservationIgnored private var tail: Task<Void, Never>?
  /// Previews keep the state they were built with: `start` doesn't reset them.
  @ObservationIgnored private var isPreview = false

  /// How long the finished "Cheers" state stays on the Lock Screen.
  public static let cheersDuration: TimeInterval = 8

  public init(client: any MakeItActivityClient) {
    self.client = client
  }

  /// A center showing `attributes` at `completedSteps`, with no Live Activity (routes, previews).
  public static func preview(_ attributes: MakeItActivityAttributes, completedSteps: Int = 0)
    -> MakeItCenter
  {
    let center = MakeItCenter(client: NoLiveActivity())
    center.isPreview = true
    center.attributes = attributes
    center.session = attributes.session(.init(completedSteps: completedSteps))
    return center
  }

  /// Starts making a drink from step 1. Any other drink's activity ends: one at a time.
  /// Starting the drink already in progress keeps its progress, at the new servings and unit.
  public func start(_ attributes: MakeItActivityAttributes) {
    if isPreview { return }
    if let session, session.recipeID == attributes.recipeID, !session.isFinished {
      change(attributes)
      return
    }
    self.attributes = attributes
    let session = attributes.session(.init(completedSteps: 0))
    self.session = session
    enqueue { client in
      await client.endAll()
      await client.start(attributes, state: session.contentState)
    }
  }

  /// The same drink with new attributes (servings or units changed mid-way): keeps its progress.
  /// The Live Activity is restarted at the current step, since its attributes can't change in
  /// place. Another drink, or none yet, starts from step 1 (`start`).
  public func change(_ attributes: MakeItActivityAttributes) {
    if isPreview {
      self.attributes = attributes
      return
    }
    guard let session, session.recipeID == attributes.recipeID, !session.isFinished else {
      start(attributes)
      return
    }
    guard self.attributes != attributes else { return }
    self.attributes = attributes
    let state = session.contentState
    enqueue { client in
      await client.endAll()
      await client.start(attributes, state: state)
    }
  }

  /// Applies a step action to the drink `recipeID`. Ignored for another drink, and for stale
  /// steps (see `MakeItSession.complete(step:)`).
  public func perform(_ action: MakeItAction, recipeID: String) {
    if session?.recipeID != recipeID { restore() }
    guard var session, session.recipeID == recipeID, !session.isFinished,
      session.apply(action)
    else { return }
    self.session = session
    let state = session.contentState
    if session.isFinished {
      enqueue { await $0.finish(recipeID: recipeID, state: state, after: Self.cheersDuration) }
    } else {
      enqueue { await $0.update(recipeID: recipeID, state: state) }
    }
  }

  /// Completes the step on screen (in-app button).
  public func completeCurrentStep() {
    guard let session, let step = session.currentStep else { return }
    perform(.complete(step: step), recipeID: session.recipeID)
  }

  /// Back to the previous step (in-app button).
  public func back() {
    guard let session else { return }
    perform(.back(step: session.completedSteps), recipeID: session.recipeID)
  }

  /// Stops making the drink: the activity goes away now (a finished one keeps its Cheers).
  public func end() {
    guard let session else { return }
    let finished = session.isFinished
    self.session = nil
    attributes = nil
    if !finished { enqueue { await $0.endAll() } }
  }

  /// Picks up a drink whose activity is still running (the app was relaunched).
  public func restore() {
    guard session == nil || attributes == nil, let (attributes, state) = client.current() else {
      return
    }
    self.attributes = attributes
    session = attributes.session(state)
  }

  /// Waits until every queued activity update has been made.
  public func settle() async {
    await tail?.value
  }

  private func enqueue(_ operation: @escaping @MainActor (any MakeItActivityClient) async -> Void) {
    let previous = tail
    let client = client
    tail = Task {
      await previous?.value
      await operation(client)
    }
  }
}

/// The Live Activity side of `MakeItCenter`. `LiveMakeItActivityClient` talks to ActivityKit;
/// tests record the calls.
@MainActor
public protocol MakeItActivityClient {
  func start(_ attributes: MakeItActivityAttributes, state: MakeItActivityAttributes.ContentState)
    async
  func update(recipeID: String, state: MakeItActivityAttributes.ContentState) async
  /// Shows the finished state, then dismisses it after `delay` seconds.
  func finish(
    recipeID: String, state: MakeItActivityAttributes.ContentState, after delay: TimeInterval)
    async
  func endAll() async
  /// The running make-it activity, if any.
  func current() -> (MakeItActivityAttributes, MakeItActivityAttributes.ContentState)?
}

/// For routes and previews: no activity.
struct NoLiveActivity: MakeItActivityClient {
  func start(_: MakeItActivityAttributes, state _: MakeItActivityAttributes.ContentState) async {}
  func update(recipeID _: String, state _: MakeItActivityAttributes.ContentState) async {}
  func finish(
    recipeID _: String, state _: MakeItActivityAttributes.ContentState, after _: TimeInterval
  ) async {}
  func endAll() async {}
  func current() -> (MakeItActivityAttributes, MakeItActivityAttributes.ContentState)? { nil }
}

public struct LiveMakeItActivityClient: MakeItActivityClient {
  typealias MakeItActivity = Activity<MakeItActivityAttributes>

  public init() {}

  public func start(
    _ attributes: MakeItActivityAttributes, state: MakeItActivityAttributes.ContentState
  ) async {
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    do {
      _ = try MakeItActivity.request(
        attributes: attributes, content: .init(state: state, staleDate: nil))
    } catch {
      // Live Activities off or over the system limit: the in-app screen still works.
    }
  }

  nonisolated public func update(recipeID: String, state: MakeItActivityAttributes.ContentState)
    async
  {
    for activity in activities(recipeID) {
      await activity.update(.init(state: state, staleDate: nil))
    }
  }

  nonisolated public func finish(
    recipeID: String, state: MakeItActivityAttributes.ContentState, after delay: TimeInterval
  ) async {
    for activity in activities(recipeID) {
      await activity.end(
        .init(state: state, staleDate: nil), dismissalPolicy: .after(.now + delay))
    }
  }

  nonisolated public func endAll() async {
    for activity in MakeItActivity.activities {
      await activity.end(nil, dismissalPolicy: .immediate)
    }
  }

  public func current() -> (MakeItActivityAttributes, MakeItActivityAttributes.ContentState)? {
    guard let activity = MakeItActivity.activities.first(where: { $0.activityState == .active })
    else { return nil }
    return (activity.attributes, activity.content.state)
  }

  nonisolated private func activities(_ recipeID: String) -> [MakeItActivity] {
    MakeItActivity.activities.filter { $0.attributes.recipeID == recipeID }
  }
}
