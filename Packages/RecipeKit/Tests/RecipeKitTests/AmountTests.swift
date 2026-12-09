import Foundation
import Testing
@testable import RecipeKit

@Suite("Amounts")
struct AmountTests {
    @Test func scalingMultipliesMeasuredAmounts() {
        #expect(Amount.ml(22.5).scaled(by: 2) == .ml(45))
        let range = Amount.measured(Measure(6, upTo: 8, .leaf)).scaled(by: 0.5)
        #expect(range == .measured(Measure(3, upTo: 4, .leaf)))
    }

    @Test func approximateAmountsDontScale() {
        let topUp = Amount.approximate(.topUp)
        #expect(topUp.scaled(by: 3) == topUp)
    }

    @Test func convertsBetweenVolumeUnits() throws {
        let oz = try #require(Measure(45, .ml).converted(to: .oz))
        #expect(oz.value == 1.5)
        #expect(Measure(2, .barSpoon).millilitres == 10)
        #expect(Measure(2, .dash).converted(to: .ml) == nil)
    }

    @Test func decodesAllJSONForms() throws {
        func decode(_ s: String) throws -> Amount { try JSONDecoder().decode(Amount.self, from: Data(s.utf8)) }
        #expect(try decode(#"{"value": 30, "unit": "ml"}"#) == .ml(30))
        #expect(try decode(#"{"value": 2, "upTo": 3, "unit": "slice"}"#) == .measured(Measure(2, upTo: 3, .slice)))
        #expect(try decode(#"{"approx": "few", "unit": "dash"}"#) == .approximate(.few, unit: .dash))
        #expect(try decode(#"{"approx": "splash"}"#) == .approximate(.splash))
        #expect(throws: DecodingError.self) { try decode(#"{"value": 1, "unit": "bucket"}"#) }
        #expect(throws: DecodingError.self) { try decode(#"{"approx": "few", "value": 1, "unit": "dash"}"#) }
    }

    @Test func recipeScalingLeavesGarnishesAlone() throws {
        let negroni = try #require(try SeedCatalog.bundled().recipes.first { $0.id == "iba.negroni" })
        let double = negroni.scaled(by: 2)
        #expect(double.mixIngredients.allSatisfy { $0.amount == .ml(60) })
        #expect(double.garnishes == negroni.garnishes)
    }
}
