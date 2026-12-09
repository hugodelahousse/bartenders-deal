import Foundation

public enum Technique: String, Codable, Hashable, Sendable, CaseIterable {
    case shake
    case stir
    /// Built directly in the serving glass.
    case build
    case blend
    case swizzle
    /// Muddled in the glass, then built (Caipirinha, Mojito, Old Fashioned…).
    case muddle
}

public enum Glass: String, Codable, Hashable, Sendable, CaseIterable {
    /// Stemmed cocktail glass: martini, coupe or Nick & Nora.
    case cocktail
    /// Old fashioned / rocks glass.
    case rocks
    case doubleRocks
    case highball
    case flute
    case wine
    case goblet
    case hurricane
    /// Footed copo / coppa glass used for blended tiki drinks.
    case copo
    case tiki
    case julepCup
    case copperMug
    case irishCoffee
    /// Clay or terracotta cup.
    case clayCup
}

public enum Ice: String, Codable, Hashable, Sendable, CaseIterable {
    /// Served up, no ice in the glass.
    case none
    case cubes
    case crushed
    case cracked
    case pebble
}

/// Facets used for browsing and filtering.
public struct RecipeTags: Codable, Hashable, Sendable {
    /// Main spirits, most prominent first. Empty for spirit-free bases (e.g. a wine-only Kir).
    public var baseSpirits: [BaseSpirit]
    public var flavors: [FlavorProfile]
    public var strength: Strength

    public init(baseSpirits: [BaseSpirit], flavors: [FlavorProfile], strength: Strength) {
        self.baseSpirits = baseSpirits
        self.flavors = flavors
        self.strength = strength
    }
}

public enum BaseSpirit: String, Codable, Hashable, Sendable, CaseIterable {
    case gin
    case vodka
    case rum
    case rhumAgricole
    case cachaca
    case tequila
    case mezcal
    case whiskey
    case scotch
    case brandy
    case pisco
    case grappa
    case aguardiente
    /// Aperitivo bitters, amari and liqueurs that carry the drink (Campari, Aperol, Fernet, Chartreuse…).
    case bitterOrLiqueur
    /// Wine, sparkling wine, port or sherry.
    case wine
}

public enum FlavorProfile: String, Codable, Hashable, Sendable, CaseIterable {
    case sour
    case sweet
    case bitter
    case herbal
    case fruity
    case citrus
    case tropical
    case creamy
    case spicy
    case smoky
    case coffee
    case floral
    case spiritForward
    case refreshing
    case sparkling
}

/// Rough perceived strength, judged from the spec (spirit volume vs. dilution).
public enum Strength: String, Codable, Hashable, Sendable, CaseIterable, Comparable {
    case light
    case medium
    case strong

    private var rank: Int {
        switch self {
        case .light: 0
        case .medium: 1
        case .strong: 2
        }
    }

    public static func < (lhs: Strength, rhs: Strength) -> Bool { lhs.rank < rhs.rank }
}
