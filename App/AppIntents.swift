import AppFeatures
import AppIntents

/// Registers the intents defined in packages (the Live Activity's buttons) with the app, which is
/// where the system performs them.
struct BartendersDealIntents: AppIntentsPackage {
  static var includedPackages: [any AppIntentsPackage.Type] { [AppFeaturesIntents.self] }
}
