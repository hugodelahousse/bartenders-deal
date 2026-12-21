import SwiftUI

#if DEBUG || AUTOMATION

/// The art-direction mockups rebuilt from design-system parts only. A reference for feature
/// work and a check that the parts compose; not the real screens (those belong to feature issues).
struct SampleBrowse: View {
  @State private var mood: String? = "Spirit-forward"

  var body: some View {
    TabView {
      Tab("Tonight", systemImage: "wineglass") { tonight }
      Tab("Library", systemImage: "list.bullet") { Color.clear }
      Tab("My Bar", systemImage: "cabinet") { Color.clear }
      Tab(role: .search) { Color.clear }
    }
    .lowLightTheme()
  }

  private var tonight: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        HStack(alignment: .bottom) {
          Text("Good \(Text("evening").italic().foregroundStyle(.accent))")
            .textStyle(.display)
          Spacer()
          GlassIconButton("Profile", systemImage: "person.fill") {}
        }
        .padding(.horizontal, Theme.Space.xs)
        Text("What's the mood tonight?")
          .textStyle(.body)
          .foregroundStyle(.textSecondary)
          .padding(.horizontal, Theme.Space.xs)
          .padding(.top, 6)
          .padding(.bottom, 14)
        ChipBar(["Spirit-forward", "Bright & sour", "Bitter", "After dinner"], selection: $mood) {
          $0
        }
        .padding(.horizontal, -Theme.Space.gutter)
        RecipeCard(
          "Negroni", artwork: .placeholder(.init(key: .low, glass: .rocks)), size: .hero,
          meta: "Stirred · 3 ingredients · 3 min"
        ) {
          GlassIconButton("Favorite", systemImage: "heart", size: Theme.Size.iconButtonLarge) {}
        }
        .padding(.top, 14)
        HStack(spacing: Theme.Space.cardGap) {
          RecipeCard(
            "Last Word",
            artwork: .placeholder(
              .init(key: .low, glass: .coupe, liquid: PlaceholderArt.Liquids.lastWord)),
            eyebrow: "Shaken")
          RecipeCard(
            "Espresso Martini",
            artwork: .placeholder(
              .init(key: .low, glass: .coupe, liquid: PlaceholderArt.Liquids.espresso)),
            eyebrow: "Shaken")
        }
        .padding(.top, Theme.Space.cardGap)
      }
      .padding(.horizontal, Theme.Space.gutter)
      .padding(.bottom, Theme.Space.section)
    }
    .background(Color.dsBackground)
  }
}

struct SampleDetail: View {
  let art: PlaceholderArt
  @State private var servings = 2
  @State private var unit = "ml"
  @State private var isFavorite = true

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        RecipeHeader(
          "Negroni", artwork: .placeholder(art), eyebrow: "Stirred · Rocks · Large cube",
          description: "Bitter, sweet, a little dangerous. Equal parts and a long, cold stir.")
        HStack {
          ServingsStepper(count: $servings)
          Spacer()
          SegmentedToggle([("ml", "ml"), ("oz", "oz")], selection: $unit)
        }
        .padding(.top, 18)
        .padding(.bottom, 6)
        .padding(.horizontal, Theme.Space.textInset)
        VStack(spacing: 0) {
          IngredientRow("Gin", quantity: amount(30), unit: unit)
          IngredientRow("Campari", quantity: amount(30), unit: unit)
          IngredientRow("Sweet vermouth", quantity: amount(30), unit: unit)
        }
        .padding(.horizontal, Theme.Space.textInset)
      }
    }
    .ignoresSafeArea(edges: .top)
    .scrollIndicators(.hidden)
    .overlay(alignment: .top) {
      GlassEffectContainer(spacing: Theme.Space.s) {
        HStack {
          GlassIconButton("Back", systemImage: "chevron.left") {}
          Spacer()
          HStack(spacing: Theme.Space.s) {
            GlassIconButton("Share", systemImage: "square.and.arrow.up") {}
            GlassIconButton("Favorite", systemImage: "heart", isOn: isFavorite) {
              isFavorite.toggle()
            }
          }
        }
      }
      .padding(.horizontal, Theme.Space.gutter)
    }
    .cornerAction("Mix it", systemImage: "play.fill") {}
    .lowLightTheme()
  }

  private func amount(_ ml: Double) -> String {
    let value = ml * Double(servings)
    return unit == "ml"
      ? value.formatted(.number.precision(.fractionLength(0)))
      : (value / 30).formatted(.number.precision(.fractionLength(0...1)))
  }
}

#endif
