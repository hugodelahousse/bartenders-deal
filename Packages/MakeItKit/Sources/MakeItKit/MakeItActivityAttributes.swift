import ActivityKit
import Foundation

/// The "Make it" Live Activity. Everything that doesn't change while making the drink is static
/// (name, the steps with their quantities, the glyph); the content state is just how many steps
/// are done, so updates stay tiny and either process can rebuild the session from a running
/// activity. Servings or units changing mid-way start a new activity (`MakeItCenter.change`).
public struct MakeItActivityAttributes: ActivityAttributes, Hashable, Sendable {
  public struct ContentState: Codable, Hashable, Sendable {
    public var completedSteps: Int

    public init(completedSteps: Int) {
      self.completedSteps = completedSteps
    }
  }

  public var recipeID: String
  public var name: String
  public var steps: [MakeItActivityStep]
  public var glyph: DrinkGlyph

  public init(recipeID: String, name: String, steps: [MakeItActivityStep], glyph: DrinkGlyph) {
    self.recipeID = recipeID
    self.name = name
    self.steps = steps
    self.glyph = glyph
  }

  public func session(_ state: ContentState) -> MakeItSession {
    MakeItSession(recipeID: recipeID, stepCount: steps.count, completedSteps: state.completedSteps)
  }
}

/// One method step, already scaled and formatted by the app: the sentence as runs, ingredients
/// with their quantities inline ("Pour in the **30 ml gin**, …"), and what it pours in short.
///
/// Encoded with one-letter keys and nothing for defaults: ActivityKit caps attributes and content
/// state at 4 KB, and the Zombie's first step alone pours eight things.
public struct MakeItActivityStep: Codable, Hashable, Sendable {
  public struct Run: Codable, Hashable, Sendable {
    public var text: String
    public var isIngredient: Bool
    /// "30" in "30 ml gin"; `nil` for plain text and ingredients shown without one.
    public var quantity: String?
    /// Before the text: "ml".
    public var unit: String?
    /// After the text, a count noun it lacks: "leaves" in "10 basil leaves".
    public var noun: String?

    public init(
      _ text: String, isIngredient: Bool = false, quantity: String? = nil, unit: String? = nil,
      noun: String? = nil
    ) {
      self.text = text
      self.isIngredient = isIngredient
      self.quantity = quantity
      self.unit = unit
      self.noun = noun
    }

    private enum CodingKeys: String, CodingKey {
      case text = "t", isIngredient = "i", quantity = "q", unit = "u", noun = "n"
    }

    public init(from decoder: any Decoder) throws {
      let c = try decoder.container(keyedBy: CodingKeys.self)
      text = try c.decode(String.self, forKey: .text)
      isIngredient = try c.decodeIfPresent(Bool.self, forKey: .isIngredient) ?? false
      quantity = try c.decodeIfPresent(String.self, forKey: .quantity)
      unit = try c.decodeIfPresent(String.self, forKey: .unit)
      noun = try c.decodeIfPresent(String.self, forKey: .noun)
    }

    public func encode(to encoder: any Encoder) throws {
      var c = encoder.container(keyedBy: CodingKeys.self)
      try c.encode(text, forKey: .text)
      if isIngredient { try c.encode(true, forKey: .isIngredient) }
      try c.encodeIfPresent(quantity, forKey: .quantity)
      try c.encodeIfPresent(unit, forKey: .unit)
      try c.encodeIfPresent(noun, forKey: .noun)
    }

    /// "30 ml gin", "10 basil leaves", or just the text.
    public var plain: String {
      guard let quantity else { return text }
      return ([quantity, unit, text, noun].compactMap { $0 }).joined(separator: " ")
    }
  }

  /// What a step pours, short enough for the compact Dynamic Island: "30 ml" once, or "30 ml ×3"
  /// for three equal pours.
  public struct Pour: Codable, Hashable, Sendable {
    public var quantity: String
    public var unit: String?
    public var times: Int

    public init(quantity: String, unit: String?, times: Int = 1) {
      self.quantity = quantity
      self.unit = unit
      self.times = times
    }

    private enum CodingKeys: String, CodingKey { case quantity = "q", unit = "u", times = "x" }
  }

  public var runs: [Run]
  /// `nil` when the step pours nothing measured, or several different amounts.
  public var pour: Pour?

  public init(_ runs: [Run], pour: Pour? = nil) {
    self.runs = runs
    self.pour = pour
  }

  private enum CodingKeys: String, CodingKey { case runs = "r", pour = "p" }

  /// The step in plain words, quantities included, for VoiceOver.
  public var plain: String { runs.map(\.plain).joined() }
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
