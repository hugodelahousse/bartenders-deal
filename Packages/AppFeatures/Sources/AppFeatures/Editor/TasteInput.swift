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
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize

  private var isSuggestion: Bool { taste == nil && suggestion != nil }
  private var shown: RecipeTaste { taste ?? suggestion ?? RecipeTaste() }

  /// Keeping or changing a guess takes its line away, which moves the rest of the form.
  private var motion: Animation? {
    Theme.Motion.unlessReduced(Theme.Motion.snappy, reduceMotion: reduceMotion)
  }

  /// Too narrow for three chips with their names whole (a closed iPhone Duo).
  @State private var isNarrow = false

  /// Three by two, or two by three; one profile per line at the accessibility sizes. Never more
  /// than three across, however wide the form: smaller chips lose their names.
  private var columns: [GridItem] {
    let count = typeSize.isAccessibilitySize ? 1 : isNarrow ? 2 : 3
    return Array(repeating: GridItem(.flexible(), spacing: Theme.Space.s), count: count)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      LazyVGrid(
        columns: columns,
        alignment: .leading, spacing: Theme.Space.s
      ) {
        ForEach(RecipeTaste.Profile.allCases, id: \.self) { profile in
          TasteLevelChip(profile: profile, level: shown[profile], isSuggestion: isSuggestion) {
            var next = shown
            next[profile] = (next[profile] + 1) % (RecipeTaste.levels.upperBound + 1)
            withAnimation(motion) { taste = next }
          }
        }
      }
      if isSuggestion {
        let line =
          typeSize.isAccessibilitySize
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.s))
          : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        line {
          Text("A guess from the ingredients. Tap to adjust.")
            .textStyle(.meta)
            .foregroundStyle(.textSecondary)
          if !typeSize.isAccessibilitySize { Spacer(minLength: Theme.Space.s) }
          Button("Looks right") { withAnimation(motion) { taste = suggestion } }
            .textStyle(.label)
            .accessibilityIdentifier("editor.taste.accept")
        }
      }
    }
    .onGeometryChange(for: Bool.self) {
      $0.size.width < 316
    } action: {
      isNarrow = $0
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
        Text(TasteAxis(profile).displayName)
          .textStyle(.label)
          .lineLimit(1)
          .minimumScaleFactor(0.85)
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
      .padding(.horizontal, Theme.Space.m)
      .frame(minHeight: Theme.Size.control)
      .background {
        if isOn { Capsule().fill(Color.selection) }
      }
      .glassControl()
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(TasteAxis(profile).displayName)
    .accessibilityValue(Self.levelNames[level])
    .accessibilityHint("Tap to change how much")
    .accessibilityIdentifier("editor.taste.\(profile.rawValue)")
  }

  /// VoiceOver's value for each level, 0 to 3.
  static var levelNames: [String] {
    [
      String(localized: "None", comment: "VoiceOver value of a taste chip: not this taste at all"),
      String(localized: "A little", comment: "VoiceOver value of a taste chip: level 1 of 3"),
      String(localized: "Clearly", comment: "VoiceOver value of a taste chip: level 2 of 3"),
      String(localized: "A lot", comment: "VoiceOver value of a taste chip: level 3 of 3"),
    ]
  }
}
