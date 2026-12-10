import CatalogKit
import RecipeKit
import SwiftUI

/// The editor's Taste section (journey 6): the six profiles as chips. A tap adds a level (a
/// little, clearly, a lot) and a fourth tap clears it, so several profiles can be strong at once.
///
/// A recipe without a taste shows the app's guess from its ingredients, dimmed: "Looks right"
/// keeps it, and tapping a chip starts from it. Left alone, nothing is saved and the app keeps
/// guessing quietly; a guess is never stored as if someone had said it.
struct TasteInput: View {
  @Binding var taste: RecipeTaste?
  /// The estimate from the ingredients, shown until the user sets a taste.
  let suggestion: RecipeTaste?

  private var isSuggestion: Bool { taste == nil && suggestion != nil }
  private var shown: RecipeTaste { taste ?? suggestion ?? RecipeTaste() }

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      LazyVGrid(
        columns: [GridItem(.adaptive(minimum: 100), spacing: Theme.Space.s)],
        alignment: .leading, spacing: Theme.Space.s
      ) {
        ForEach(RecipeTaste.Profile.allCases, id: \.self) { profile in
          TasteLevelChip(profile: profile, level: shown[profile], isSuggestion: isSuggestion) {
            var next = shown
            next[profile] = (next[profile] + 1) % (RecipeTaste.levels.upperBound + 1)
            withAnimation(Theme.Motion.snappy) { taste = next }
          }
        }
      }
      if isSuggestion {
        HStack(alignment: .firstTextBaseline) {
          Text("A guess from the ingredients. Tap to adjust.")
            .textStyle(.meta)
            .foregroundStyle(.textSecondary)
          Spacer(minLength: Theme.Space.s)
          Button("Looks right") { withAnimation(Theme.Motion.snappy) { taste = suggestion } }
            .textStyle(.label)
            .accessibilityIdentifier("editor.taste.accept")
        }
      }
    }
    .padding(.vertical, Theme.Space.xs)
  }
}

/// "Bitter •••": a profile and its level as up to three dots.
private struct TasteLevelChip: View {
  let profile: RecipeTaste.Profile
  let level: Int
  let isSuggestion: Bool
  let action: () -> Void

  /// Cream once the user has said so; a guess stays glass, its level only in the dots.
  private var isOn: Bool { level > 0 && !isSuggestion }

  var body: some View {
    Button(action: action) {
      HStack(spacing: Theme.Space.xs) {
        Text(TasteAxis(profile).title)
          .textStyle(.label)
          .lineLimit(1)
        Spacer(minLength: 0)
        HStack(spacing: 3) {
          ForEach(1...RecipeTaste.levels.upperBound, id: \.self) { dot in
            Circle()
              .fill(dot <= level ? AnyShapeStyle(.primary) : AnyShapeStyle(.quaternary))
              .frame(width: 5, height: 5)
          }
        }
      }
      .foregroundStyle(
        isOn ? Color.onSelection : (level > 0 ? Color.textPrimary : Color.textSecondary)
      )
      .padding(.horizontal, 14)
      .frame(minHeight: Theme.Size.control)
      .background {
        if isOn { Capsule().fill(Color.selection).printGrain() }
      }
      .glassControl()
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(TasteAxis(profile).title)
    .accessibilityValue(Self.levelNames[level])
    .accessibilityHint("Tap to change how much")
    .accessibilityIdentifier("editor.taste.\(profile.rawValue)")
  }

  static let levelNames = ["None", "A little", "Clearly", "A lot"]
}
