import Foundation

/// One line of a recipe: "30 ml Gin", "Few dashes Angostura bitters", "Top up with soda water".
public struct RecipeIngredient: Codable, Hashable, Sendable {
    public var name: String
    /// `nil` when the spec gives no amount (most garnishes).
    public var amount: Amount?
    public var isOptional: Bool
    public var isGarnish: Bool
    /// Short qualifier shown after the name, e.g. "cut into wedges", "chilled".
    public var note: String?

    public init(
        name: String,
        amount: Amount? = nil,
        isOptional: Bool = false,
        isGarnish: Bool = false,
        note: String? = nil
    ) {
        self.name = name
        self.amount = amount
        self.isOptional = isOptional
        self.isGarnish = isGarnish
        self.note = note
    }

    public func scaled(by factor: Double) -> RecipeIngredient {
        var copy = self
        copy.amount = amount?.scaled(by: factor)
        return copy
    }

    enum CodingKeys: String, CodingKey { case name, amount, isOptional = "optional", isGarnish = "garnish", note }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        amount = try c.decodeIfPresent(Amount.self, forKey: .amount)
        isOptional = try c.decodeIfPresent(Bool.self, forKey: .isOptional) ?? false
        isGarnish = try c.decodeIfPresent(Bool.self, forKey: .isGarnish) ?? false
        note = try c.decodeIfPresent(String.self, forKey: .note)
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encodeIfPresent(amount, forKey: .amount)
        if isOptional { try c.encode(true, forKey: .isOptional) }
        if isGarnish { try c.encode(true, forKey: .isGarnish) }
        try c.encodeIfPresent(note, forKey: .note)
    }
}
