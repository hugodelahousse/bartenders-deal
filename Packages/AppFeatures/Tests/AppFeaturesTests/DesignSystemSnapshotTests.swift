import SnapshotTesting
import SwiftUI
import Testing

@testable import AppFeatures

/// One snapshot per design-system component (and per art key where artwork is involved).
/// Renders to `artifacts/snapshots/` (see `renderSnapshot`).
@MainActor
@Suite struct DesignSystemSnapshotTests {
  private func snap(
    _ view: some View, width: CGFloat = 402, size: DynamicTypeSize = .large,
    named name: String? = nil, testName: String = #function, line: UInt = #line
  ) {
    let content =
      view
      .padding(Theme.Space.gutter)
      .frame(width: width)
      .lowLightTheme()
      .dynamicTypeSize(size)
    renderSnapshot(
      of: content,
      as: .image(
        precision: 0.99, perceptualPrecision: 0.98, layout: .sizeThatFits,
        traits: .init(userInterfaceStyle: .dark)),
      named: name, testName: testName, line: line)
  }

  @Test func primaryAction() {
    snap(
      VStack(spacing: Theme.Space.l) {
        Button {
        } label: {
          Label("Mix it · 4 steps", systemImage: "play")
        }
        .buttonStyle(.primaryAction)
        Button("Mix it") {}.buttonStyle(.primaryAction).disabled(true)
      })
  }

  @Test func secondaryAndIconButtons() {
    snap(
      HStack(spacing: Theme.Space.m) {
        Button("Add to My Bar") {}.buttonStyle(.secondaryAction)
        GlassIconButton("Back", systemImage: "chevron.left") {}
        GlassIconButton("Favorite", systemImage: "heart") {}
        GlassIconButton("Favorite", systemImage: "heart", isOn: true) {}
      })
  }

  @Test func trademarkNotice() {
    snap(TrademarkNoticeView())
  }

  @Test func tagChips() {
    snap(
      HStack(spacing: Theme.Space.s) {
        TagChip("Spirit-forward", isSelected: true) {}
        TagChip("Bitter") {}
        TagChip("Gin", systemImage: "leaf") {}
      })
  }

  @Test func menuChips() {
    snap(
      HStack(spacing: Theme.Space.s) {
        MenuChip("Spirit") { Button("Gin") {} }
        MenuChip("Gin +1", isSelected: true) { Button("Gin") {} }
        Button("Clear filters") {}.buttonStyle(.textAction)
      })
  }

  @Test func stepperAndSegmented() {
    snap(
      HStack {
        ServingsStepper(count: .constant(2))
        Spacer()
        SegmentedToggle([("ml", "ml"), ("oz", "oz")], selection: .constant("ml"))
      })
  }

  @Test func searchField() {
    snap(
      VStack(spacing: Theme.Space.m) {
        SearchField(text: .constant(""))
        SearchField(text: .constant("negroni"))
      })
  }

  @Test func sectionHeader() {
    snap(
      VStack(spacing: Theme.Space.xxl) {
        SectionHeader("Tonight", eyebrow: "Spirit-forward", actionTitle: "See all") {}
        SectionHeader("Method")
      })
  }

  @Test func ingredientRows() {
    snap(rows)
  }

  @Test func ingredientRowsAccessibilitySize() {
    snap(rows, size: .accessibility3)
  }

  private var rows: some View {
    VStack(spacing: 0) {
      IngredientRow("Gin", quantity: "30", unit: "ml", note: "London dry")
      IngredientRow("Campari", quantity: "30", unit: "ml", isMissing: true)
      IngredientRow("Orange peel", quantity: "1", showsDivider: false)
    }
  }

  @Test(arguments: PlaceholderArt.Key.allCases)
  func heroCard(_ key: PlaceholderArt.Key) {
    snap(
      RecipeCard(
        "Negroni", artwork: .placeholder(.init(key: key)), size: .hero,
        meta: "Stirred · 3 ingredients · 3 min"
      ) {
        GlassIconButton("Favorite", systemImage: "heart", size: Theme.Size.iconButtonLarge) {}
      },
      named: key.rawValue)
  }

  @Test(arguments: PlaceholderArt.Key.allCases)
  func compactCards(_ key: PlaceholderArt.Key) {
    snap(
      HStack(spacing: Theme.Space.cardGap) {
        RecipeCard(
          "Last Word",
          artwork: .placeholder(
            .init(key: key, glass: .coupe, liquid: PlaceholderArt.Liquids.lastWord)),
          eyebrow: "Shaken")
        RecipeCard(
          "Espresso Martini",
          artwork: .placeholder(
            .init(key: key, glass: .coupe, liquid: PlaceholderArt.Liquids.espresso)),
          eyebrow: "Shaken")
      },
      named: key.rawValue)
  }

  @Test func cardsAccessibilitySize() {
    snap(
      VStack(spacing: Theme.Space.cardGap) {
        RecipeCard(
          "Negroni", artwork: .placeholder(.init(key: .high)), size: .hero,
          meta: "Stirred · 3 ingredients · 3 min")
        RecipeCard("Espresso Martini", artwork: .placeholder(.init(key: .high)), eyebrow: "Shaken")
          .frame(width: 186)
      },
      size: .accessibility2)
  }

  @Test(arguments: [PlaceholderArt.Key.low, .high])
  func recipeHeader(_ key: PlaceholderArt.Key) {
    snap(
      RecipeHeader(
        "Negroni", artwork: .placeholder(.init(key: key)), eyebrow: "Stirred · Rocks",
        description: "Bitter, sweet, a little dangerous."
      )
      .padding(-Theme.Space.gutter),
      named: key.rawValue)
  }

  @Test func missingAssetFallsBackToPlaceholder() {
    snap(RecipeCard("Sazerac", artwork: .asset("does-not-exist"), eyebrow: "Stirred"), width: 220)
  }

  @Test func emptyState() {
    snap(
      EmptyState(
        "Nothing on the shelf", systemImage: "wineglass",
        message: "Add the bottles you have and we'll show what you can mix tonight.",
        actionTitle: "Add bottles"
      ) {})
  }
}
