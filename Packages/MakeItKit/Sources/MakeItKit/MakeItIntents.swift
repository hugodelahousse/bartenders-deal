import AppIntents

/// Live Activity buttons run from the Lock Screen. Checking off a cocktail step isn't sensitive,
/// so they must not ask for Face ID or the passcode: they read and write only the activity's own
/// state (ActivityKit), never a protected file.

/// The Live Activity's "Done" button: completes `step` of `recipeID`.
///
/// A `LiveActivityIntent` runs in the app's process (the system launches it in the background if
/// needed), so it updates the in-app screen as well as the activity.
public struct CompleteMakeItStepIntent: LiveActivityIntent {
  public static let title: LocalizedStringResource = "Complete Step"
  public static let isDiscoverable = false
  public static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  @Parameter(title: "Recipe") public var recipeID: String
  @Parameter(title: "Step") public var step: Int

  public init() {}

  public init(recipeID: String, step: Int) {
    self.recipeID = recipeID
    self.step = step
  }

  public func perform() async throws -> some IntentResult {
    await Self.handle(recipeID: recipeID, step: step, in: .shared)
    return .result()
  }

  /// What `perform` does, against any center (tests pass their own).
  @MainActor
  public static func handle(recipeID: String, step: Int, in center: MakeItCenter) async {
    center.perform(.complete(step: step), recipeID: recipeID)
    await center.settle()
  }
}

/// The Live Activity's back button: un-checks the step before `step`.
public struct PreviousMakeItStepIntent: LiveActivityIntent {
  public static let title: LocalizedStringResource = "Previous Step"
  public static let isDiscoverable = false
  public static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  @Parameter(title: "Recipe") public var recipeID: String
  @Parameter(title: "Step") public var step: Int

  public init() {}

  public init(recipeID: String, step: Int) {
    self.recipeID = recipeID
    self.step = step
  }

  public func perform() async throws -> some IntentResult {
    await Self.handle(recipeID: recipeID, step: step, in: .shared)
    return .result()
  }

  @MainActor
  public static func handle(recipeID: String, step: Int, in center: MakeItCenter) async {
    center.perform(.back(step: step), recipeID: recipeID)
    await center.settle()
  }
}

/// Lets the app and the widget extension register this package's intents
/// (`AppIntentsPackage.includedPackages`).
public struct MakeItKitIntents: AppIntentsPackage {}
