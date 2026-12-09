import ActivityKit
import Foundation

/// The "Make it" Live Activity. Everything that doesn't change while making the drink is static
/// (name, the steps' plain text, the glyph); the content state is just how many steps are done,
/// so updates stay tiny and either process can rebuild the session from a running activity.
///
/// Steps must already be plain text: no ingredient markup (`{0:gin}`), no formatting.
public struct MakeItActivityAttributes: ActivityAttributes, Hashable, Sendable {
  public struct ContentState: Codable, Hashable, Sendable {
    public var completedSteps: Int

    public init(completedSteps: Int) {
      self.completedSteps = completedSteps
    }
  }

  public var recipeID: String
  public var name: String
  public var steps: [String]
  /// What each step pours, already scaled and formatted ("30 ml Gin · 30 ml Campari"); empty
  /// for steps that don't add anything measured.
  public var quantities: [String]
  public var glyph: DrinkGlyph

  public init(
    recipeID: String, name: String, steps: [String], quantities: [String] = [], glyph: DrinkGlyph
  ) {
    self.recipeID = recipeID
    self.name = name
    self.steps = steps
    self.quantities = quantities
    self.glyph = glyph
  }

  public func session(_ state: ContentState) -> MakeItSession {
    MakeItSession(recipeID: recipeID, stepCount: steps.count, completedSteps: state.completedSteps)
  }
}

extension MakeItSession {
  public var contentState: MakeItActivityAttributes.ContentState {
    .init(completedSteps: completedSteps)
  }
}

/// A small drawing of the drink for the Lock Screen and Dynamic Island: the silhouette of its
/// glass, filled with the drink's color. The app derives it from the procedural art (#31).
public struct DrinkGlyph: Codable, Hashable, Sendable {
  public enum Vessel: String, Codable, Hashable, Sendable, CaseIterable {
    /// Cocktail glass / coupe: a V or bowl on a stem.
    case coupe
    /// Wine glass, goblet, copo, hurricane: a rounded bowl on a stem.
    case bowl
    case flute
    /// Rocks and double rocks.
    case tumbler
    /// Highball, Collins.
    case tall
    /// Mugs and cups with a handle or an opaque body (tiki, copper, julep, clay, Irish coffee).
    case mug
  }

  public var vessel: Vessel
  /// Drink color, 0xRRGGBB.
  public var color: UInt32

  public init(vessel: Vessel, color: UInt32) {
    self.vessel = vessel
    self.color = color
  }
}
