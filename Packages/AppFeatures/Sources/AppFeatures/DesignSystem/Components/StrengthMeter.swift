import RecipeKit
import SwiftUI

/// Three rising ticks, filled to a drink's strength: read at a glance, no words. The same
/// everywhere a drink's strength shows (journey 1 rows, search results).
struct StrengthMeter: View {
  let strength: Strength

  private var level: Int {
    switch strength {
    case .light: 1
    case .medium: 2
    case .strong: 3
    }
  }

  var body: some View {
    HStack(alignment: .bottom, spacing: 2) {
      ForEach(1...3, id: \.self) { tick in
        Capsule()
          .fill(tick <= level ? Color.textSecondary : Color.hairline)
          .frame(width: 3, height: 6 + CGFloat(tick) * 3)
      }
    }
    .frame(height: 15, alignment: .bottom)
    .accessibilityElement()
    .accessibilityLabel("\(strength.rawValue.capitalized) strength")
  }
}
