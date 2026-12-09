import Foundation

/// How much of an ingredient to use. Structured (never a free string) so amounts
/// can be scaled for several servings and converted between ml and oz.
///
/// JSON forms:
/// - `{"value": 30, "unit": "ml"}`
/// - `{"value": 6, "upTo": 8, "unit": "leaf"}` (a range)
/// - `{"approx": "few", "unit": "dash"}`
/// - `{"approx": "topUp"}`, `{"approx": "splash"}`, `{"approx": "toTaste"}`
public enum Amount: Hashable, Sendable {
    case measured(Measure)
    /// An amount the spec leaves to the bartender. Never scaled.
    case approximate(Approximation, unit: MeasureUnit? = nil)

    public static func ml(_ value: Double) -> Amount { .measured(Measure(value, .ml)) }

    public func scaled(by factor: Double) -> Amount {
        switch self {
        case .measured(let m): .measured(m.scaled(by: factor))
        case .approximate: self
        }
    }

    public var measure: Measure? {
        if case .measured(let m) = self { m } else { nil }
    }
}

public struct Measure: Codable, Hashable, Sendable {
    public var value: Double
    /// Upper bound when the spec gives a range ("6 to 8 mint leaves").
    public var upTo: Double?
    public var unit: MeasureUnit

    public init(_ value: Double, upTo: Double? = nil, _ unit: MeasureUnit) {
        self.value = value
        self.upTo = upTo
        self.unit = unit
    }

    public func scaled(by factor: Double) -> Measure {
        Measure(value * factor, upTo: upTo.map { $0 * factor }, unit)
    }

    /// Volume in millilitres, when the unit is a volume.
    public var millilitres: Double? { unit.millilitres.map { value * $0 } }

    /// Same quantity expressed in `target`, when both units are volumes.
    public func converted(to target: MeasureUnit) -> Measure? {
        guard let from = unit.millilitres, let to = target.millilitres else { return nil }
        return Measure(value * from / to, upTo: upTo.map { $0 * from / to }, target)
    }
}

public enum Approximation: String, Codable, Hashable, Sendable, CaseIterable {
    /// "A few dashes", "a few drops".
    case few
    /// A small splash.
    case splash
    /// Fill the glass up.
    case topUp
    /// Season to taste.
    case toTaste
}

public enum MeasureUnit: String, Codable, Hashable, Sendable, CaseIterable {
    // Volumes
    case ml
    case oz
    case barSpoon
    case teaspoon
    case tablespoon
    // Counts and small doses
    case dash
    case drop
    case piece
    case cube
    case leaf
    case sprig
    case slice
    case wedge
    case pinch

    /// Bar convention: 1 oz = 30 ml (the IBA specs are written on this basis,
    /// e.g. 22.5 ml = ¾ oz). Not the 29.57 ml US fluid ounce.
    public static let millilitresPerOunce = 30.0

    /// Millilitres per unit for volume units, `nil` for counts.
    public var millilitres: Double? {
        switch self {
        case .ml: 1
        case .oz: Self.millilitresPerOunce
        case .barSpoon: 5
        case .teaspoon: 5
        case .tablespoon: 15
        case .dash, .drop, .piece, .cube, .leaf, .sprig, .slice, .wedge, .pinch: nil
        }
    }

    public var isVolume: Bool { millilitres != nil }
}

extension Amount: Codable {
    private enum CodingKeys: String, CodingKey { case value, upTo, unit, approx }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let approx = try c.decodeIfPresent(Approximation.self, forKey: .approx) {
            if c.contains(.value) {
                throw DecodingError.dataCorruptedError(forKey: .value, in: c, debugDescription: "An amount is either measured or approximate, not both")
            }
            self = .approximate(approx, unit: try c.decodeIfPresent(MeasureUnit.self, forKey: .unit))
        } else {
            let value = try c.decode(Double.self, forKey: .value)
            let upTo = try c.decodeIfPresent(Double.self, forKey: .upTo)
            let unit = try c.decode(MeasureUnit.self, forKey: .unit)
            self = .measured(Measure(value, upTo: upTo, unit))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .measured(let m):
            try c.encode(m.value, forKey: .value)
            try c.encodeIfPresent(m.upTo, forKey: .upTo)
            try c.encode(m.unit, forKey: .unit)
        case .approximate(let a, let unit):
            try c.encode(a, forKey: .approx)
            try c.encodeIfPresent(unit, forKey: .unit)
        }
    }
}
