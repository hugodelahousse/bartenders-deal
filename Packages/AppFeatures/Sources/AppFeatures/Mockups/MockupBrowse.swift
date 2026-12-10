import RecipeKit
import SwiftUI

// Journeys 1 (make now), 2 (find a drink) and 6 (explore by taste).

// MARK: Shared row

/// One drink in a list: art, name, then the line that answers "can I make it, and how": the swap
/// or the missing bottle when there is one, else effort and taste. Strength sits on the right.
struct MockDrinkRow: View {
  let drink: MockDrink
  var showsCoverage = true

  var body: some View {
    HStack(spacing: Theme.Space.m) {
      ArtworkView(.recipeCentered(drink.recipe))
        .frame(width: 48, height: 56)
        .clipShape(.rect(cornerRadius: Theme.Space.s))
      VStack(alignment: .leading, spacing: 3) {
        Text(drink.recipe.name).textStyle(.cardTitle).foregroundStyle(.textPrimary)
        line
      }
      Spacer(minLength: Theme.Space.s)
      StrengthMeter(strength: drink.recipe.tags.strength)
    }
    .padding(.vertical, Theme.Space.s)
    .overlay(alignment: .bottom) { Rectangle().fill(Color.hairline).frame(height: 0.5) }
  }

  @ViewBuilder private var line: some View {
    if showsCoverage, let missing = drink.missing.first {
      HStack(spacing: 4) {
        Image(systemName: "circle.dashed").imageScale(.small).foregroundStyle(Color.flare)
        Text("Missing: \(missing)")
      }
      .textStyle(.meta).foregroundStyle(.textSecondary)
    } else if showsCoverage, !drink.swaps.isEmpty {
      MockCoverage.swapsText(drink.swaps)
        .textStyle(.meta).foregroundStyle(.textSecondary)
        .accessibilityLabel(MockCoverage.spokenSwaps(drink.swaps))
    } else {
      Text("\(MockEffort.meta(drink.recipe)) · \(drink.taste.headline)")
        .textStyle(.meta).foregroundStyle(.textSecondary)
    }
  }
}

private func moodChips(selected: String = "Any") -> some View {
  ScrollView(.horizontal) {
    HStack(spacing: Theme.Space.s) {
      ForEach(["Any", "Bitter", "Sour", "Refreshing", "Strong", "Quick"], id: \.self) { mood in
        TagChip(mood, isSelected: mood == selected) {}
      }
    }
    .padding(.horizontal, Theme.Space.gutter)
  }
  .scrollIndicators(.hidden)
}

// MARK: J1 · A: Tonight, a ranked list

/// "What can I make right now": ready drinks first, ranked by taste and effort, then the ones a
/// swap makes possible, then the bottles that would unlock more.
struct MockTonightList: View {
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
          Text("Tonight").textStyle(.display).foregroundStyle(.textPrimary)
          Text("Home · 15 bottles · can make 14")
            .textStyle(.meta).foregroundStyle(.textSecondary)
        }
        .padding(.horizontal, Theme.Space.textInset)
        .padding(.bottom, Theme.Space.l)
        moodChips().padding(.bottom, Theme.Space.l)
        VStack(alignment: .leading, spacing: 0) {
          SectionHeader("Can make", detail: "14")
          ForEach(MockBar.ready) { MockDrinkRow(drink: $0) }
          SectionHeader("With substitutes", detail: "6").padding(.top, Theme.Space.xxl)
          ForEach(MockBar.withSwap) { MockDrinkRow(drink: $0) }
          SectionHeader("One ingredient away").padding(.top, Theme.Space.xxl)
          ForEach(MockBar.oneAway, id: \.bottle) { group in
            unlockRow(group.bottle, group.drinks)
          }
        }
        .padding(.horizontal, Theme.Space.textInset)
      }
      .padding(.top, Theme.Space.s)
      .padding(.bottom, Theme.Space.section)
    }
    .scrollIndicators(.hidden)
    .background(Color.dsBackground)
    .mockLabel("J1·A list")
  }

  private func unlockRow(_ bottle: String, _ drinks: [MockDrink]) -> some View {
    HStack(spacing: Theme.Space.m) {
      VStack(alignment: .leading, spacing: 3) {
        Text(bottle).textStyle(.ingredient).foregroundStyle(.textPrimary)
        Text(drinks.map(\.recipe.name).joined(separator: ", "))
          .textStyle(.meta).foregroundStyle(.textSecondary).lineLimit(1)
      }
      Spacer()
      Text("+\(drinks.count)").textStyle(.quantity).foregroundStyle(.accent)
      GlassIconButton("Add \(bottle) to shopping list", systemImage: "cart.badge.plus", size: 36) {}
    }
    .padding(.vertical, Theme.Space.m)
    .overlay(alignment: .bottom) { Rectangle().fill(Color.hairline).frame(height: 0.5) }
  }
}

// MARK: J1 · B: Tonight, one pick and shelves

/// Option B: one suggestion up top, made big (taste match, quick, everything on hand), with
/// shelves below to browse sideways.
struct MockTonightPick: View {
  var body: some View {
    let pick = MockBar.ready[0]
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.l) {
        Text("Tonight").textStyle(.display).foregroundStyle(.textPrimary)
          .padding(.horizontal, Theme.Space.textInset)
        ZStack(alignment: .bottomLeading) {
          ArtworkView(.recipeCentered(pick.recipe))
            .frame(maxWidth: .infinity)
            .frame(height: 230)
            .padding(.bottom, 110)
            .background(Color.dsSurface)
          LinearGradient(
            colors: [.clear, .black.opacity(0.85)], startPoint: .center, endPoint: .bottom)
          VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text("Because you liked the Boulevardier").textStyle(.eyebrow).foregroundStyle(
              .accent)
            Text(pick.recipe.name).textStyle(.title).foregroundStyle(.textPrimary)
            Text("\(MockEffort.meta(pick.recipe)) · \(pick.taste.headline) · all on hand")
              .textStyle(.meta).foregroundStyle(.textSecondary)
          }
          .padding(Theme.Space.xl)
        }
        .clipShape(.rect(cornerRadius: Theme.Radius.heroCard, style: .continuous))
        .padding(.horizontal, Theme.Space.gutter)
        moodChips()
        shelf("Can make", MockBar.ready.dropFirst().map { $0 })
        shelf("With substitutes", MockBar.withSwap)
        shelf("One ingredient away", MockBar.oneAway.flatMap(\.drinks))
      }
      .padding(.top, Theme.Space.s)
      .padding(.bottom, Theme.Space.section)
    }
    .scrollIndicators(.hidden)
    .background(Color.dsBackground)
    .mockLabel("J1·B pick")
  }

  private func shelf(_ title: String, _ drinks: [MockDrink]) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      SectionHeader(title, detail: "\(drinks.count)").padding(.horizontal, Theme.Space.textInset)
      ScrollView(.horizontal) {
        HStack(alignment: .top, spacing: Theme.Space.m) {
          ForEach(drinks) { drink in
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
              ArtworkView(.recipeCentered(drink.recipe))
                .frame(width: 120, height: 140)
                .background(Color.dsSurface)
                .clipShape(.rect(cornerRadius: Theme.Radius.compactCard, style: .continuous))
              Text(drink.recipe.name).textStyle(.label).foregroundStyle(.textPrimary)
              Group {
                if let missing = drink.missing.first {
                  Text("Missing: \(missing)")
                } else if !drink.swaps.isEmpty {
                  MockCoverage.swapsText(drink.swaps)
                } else {
                  Text(MockEffort.meta(drink.recipe))
                }
              }
              .textStyle(.meta).foregroundStyle(.textSecondary).lineLimit(1)
            }
            .frame(width: 120)
          }
        }
        .padding(.horizontal, Theme.Space.gutter)
      }
      .scrollIndicators(.hidden)
    }
  }
}

// MARK: J2: Search results with coverage

/// Search answers "can I make it" in the result itself, so you know before you open it.
struct MockSearchResults: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: Theme.Space.s) {
        Image(systemName: "magnifyingglass").foregroundStyle(Color.textSecondary)
        Text("negr").textStyle(.body).foregroundStyle(.textPrimary)
        Spacer()
      }
      .padding(.horizontal, Theme.Space.l)
      .frame(height: 48)
      .glassControl()
      .padding(.horizontal, Theme.Space.gutter)
      .padding(.vertical, Theme.Space.m)
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          MockDrinkRow(drink: MockBar.drink("iba.negroni"))
          MockDrinkRow(
            drink: MockBar.drink("common.negroni-sbagliato", [2: .missing]))
          MockDrinkRow(drink: MockBar.drink("common.white-negroni", [1: .missing]))
          Text("Drinks like a Negroni").textStyle(.eyebrow).foregroundStyle(.textTertiary)
            .padding(.top, Theme.Space.xxl).padding(.bottom, Theme.Space.xs)
          ForEach(
            MockTaste.similar(
              to: Fixtures.recipe("iba.negroni"), in: Fixtures.library.recipes, limit: 3),
            id: \.id
          ) { MockDrinkRow(drink: MockBar.drink($0.id)) }
        }
        .padding(.horizontal, Theme.Space.textInset)
      }
    }
    .background(Color.dsBackground)
    .mockLabel("J2 search")
  }
}

// MARK: J2/J3: Recipe detail

/// The recipe detail rebuilt around "can I make it, then make it": coverage on each line, the
/// method with quantities inline, and Make it as a labelled bar at the bottom (with servings)
/// instead of a corner icon.
struct MockDetail: View {
  enum Coverage { case perLine, summary }
  let drink: MockDrink
  var coverage: Coverage = .perLine
  var startsAtMethod = false
  var startsAtTaste = false
  var showsTaste = false
  @State private var servings = 1

  var body: some View {
    let recipe = drink.recipe
    ZStack(alignment: .bottom) {
      ScrollViewReader { proxy in
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            RecipeHeader(
              recipe.name, artwork: .recipeHero(recipe),
              eyebrow: "\(MockEffort.meta(recipe)) · \(RecipeDetailText.glass(recipe.glass))",
              description: recipe.summary)
            VStack(alignment: .leading, spacing: 0) {
              status.padding(.top, Theme.Space.xl)
              if coverage == .summary { summaryCard.padding(.top, Theme.Space.l) }
              HStack {
                Text("Ingredients").textStyle(.title2).foregroundStyle(.textPrimary)
                Spacer()
                SegmentedToggle([(VolumeUnit.ml, "ml"), (.oz, "oz")], selection: .constant(.ml))
              }
              .padding(.top, Theme.Space.xxl)
              ForEach(Array(recipe.mixIngredients.enumerated()), id: \.offset) { i, ingredient in
                row(ingredient, drink.coverage[i], isLast: i == recipe.mixIngredients.count - 1)
              }
              if showsTaste {
                MockTasteSection(recipe: recipe).padding(.top, Theme.Space.section).id("taste")
              }
              SectionHeader("Method", detail: "\(recipe.steps.count) steps")
                .padding(.top, Theme.Space.section)
                .id("method")
              ForEach(recipe.steps.indices, id: \.self) { i in
                InlineMethodRow(recipe: recipe, index: i, servings: servings)
              }
            }
            .padding(.horizontal, Theme.Space.textInset)
            .padding(.bottom, 120)
          }
        }
        .scrollIndicators(.hidden)
        .onAppear {
          if startsAtMethod { proxy.scrollTo("method", anchor: .top) }
          if startsAtTaste { proxy.scrollTo("taste", anchor: .top) }
        }
      }
      makeBar
    }
    .ignoresSafeArea(edges: .top)
    .background(Color.dsBackground)
    .mockLabel(
      showsTaste ? "J6·A in place" : coverage == .perLine ? "J2·A per line" : "J2·B summary")
  }

  /// One line under the title: the answer to "can I make it?".
  @ViewBuilder private var status: some View {
    let missing = drink.missing
    let swaps = drink.swaps
    HStack(spacing: Theme.Space.s) {
      if !missing.isEmpty {
        Image(systemName: "circle.dashed").foregroundStyle(Color.flare)
        Text("Missing: \(missing.joined(separator: ", "))")
          .foregroundStyle(.textPrimary)
        Spacer()
        Button("Add to list") {}.buttonStyle(.secondaryAction)
      } else if !swaps.isEmpty {
        Image(systemName: "checkmark.circle").foregroundStyle(Color.accent)
        Text("Can make with a substitute").foregroundStyle(.textPrimary)
      } else {
        Image(systemName: "checkmark.circle").foregroundStyle(Color.accent)
        Text("Can make").foregroundStyle(.textPrimary)
      }
    }
    .textStyle(.label)
  }

  private var summaryCard: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      ForEach(Array(zip(drink.recipe.mixIngredients, drink.coverage).enumerated()), id: \.offset) {
        _, pair in
        Group {
          if case .substitute(let with, let note, _) = pair.1 {
            Text("\(MockCoverage.swapsText([(with, pair.0.name)]))\(note.map { " · \($0)" } ?? "")")
          } else if let caption = pair.1.caption(line: pair.0.name) {
            Text("\(pair.0.name) · \(caption)")
          }
        }
        .textStyle(.meta).foregroundStyle(.textSecondary)
      }
    }
    .padding(Theme.Space.l)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: Theme.Radius.surface).fill(Color.dsSurface))
  }

  private func row(_ ingredient: RecipeIngredient, _ coverage: MockCoverage, isLast: Bool)
    -> some View
  {
    let q = IngredientQuantity(ingredient, servings: servings, volumeUnit: .ml)
    return HStack(alignment: .firstTextBaseline, spacing: Theme.Space.m) {
      if self.coverage == .perLine {
        coverage.mark.font(.system(size: 13, weight: .semibold)).frame(width: 16)
      }
      MockIngredientRow(
        name: ingredient.name, quantity: q.quantity, unit: q.unit,
        caption: self.coverage == .perLine ? coverage.caption(line: ingredient.name) : nil,
        spoken: coverage.spoken(line: ingredient.name), isMissing: coverage == .missing,
        showsDivider: !isLast)
    }
  }

  private var makeBar: some View {
    HStack(spacing: Theme.Space.m) {
      ServingsStepper(count: $servings)
      Button {
      } label: {
        Label("Make it", systemImage: "play.fill")
      }
      .buttonStyle(.primaryAction)
    }
    .padding(.horizontal, Theme.Space.gutter)
    .padding(.top, Theme.Space.m)
    .padding(.bottom, Theme.Space.s)
    .background(
      LinearGradient(
        colors: [Color.dsBackground.opacity(0), Color.dsBackground], startPoint: .top,
        endPoint: .center)
    )
  }
}

// MARK: J6 · A: taste where you already are

/// Taste on the recipe detail: six bars, then "Like this, but…" to step sideways.
struct MockTasteSection: View {
  let recipe: Recipe

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.Space.l) {
      SectionHeader("Taste")
      TasteBars(taste: MockTaste(recipe))
      Text("Like this, but…").textStyle(.eyebrow).foregroundStyle(.accent)
        .padding(.top, Theme.Space.s)
      ScrollView(.horizontal) {
        HStack(spacing: Theme.Space.s) {
          TagChip("Lighter", isSelected: true) {}
          TagChip("Sweeter") {}
          TagChip("More bitter") {}
          TagChip("Sour") {}
          TagChip("Another spirit") {}
        }
      }
      .scrollIndicators(.hidden)
      ForEach(
        MockTaste.similar(to: recipe, in: Fixtures.library.recipes, lighter: true, limit: 3),
        id: \.id
      ) { other in
        MockDrinkRow(drink: MockBar.drink(other.id), showsCoverage: false)
      }
    }
  }
}

// MARK: J6 · B: Explore, in the Search tab

/// Explore is what the Search tab shows before you type: your taste, drinks you'd like, and the
/// bottle to buy next. The search field takes plain language ("something like a Negroni, but
/// lighter"), so asking and browsing share one place, and there's no fourth tab.
///
/// Day one (`coldStart`): no history yet, so the profile is seeded from the bar's bottles and any
/// saved drinks, and one row of drinks invites a tap on the ones you like. No questionnaire.
struct MockExplore: View {
  var coldStart = false

  var body: some View {
    let seeds =
      coldStart
      ? MockBar.ready.map(\.recipe)
      : ["iba.negroni", "iba.boulevardier", "iba.manhattan"].map(Fixtures.recipe)
    let profile = MockTaste(
      values: Dictionary(
        uniqueKeysWithValues: MockTaste.Axis.allCases.map { axis in
          (axis, seeds.map { MockTaste($0)[axis] }.reduce(0, +) / Double(seeds.count))
        }))
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.l) {
        Text("Search").textStyle(.display).foregroundStyle(.textPrimary)
        HStack(spacing: Theme.Space.s) {
          Image(systemName: "magnifyingglass").foregroundStyle(Color.textSecondary)
          Text("Something like a Negroni, but lighter").textStyle(.body).foregroundStyle(
            .textTertiary)
        }
        .padding(.horizontal, Theme.Space.l)
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .glassControl()
        VStack(alignment: .leading, spacing: Theme.Space.m) {
          HStack(alignment: .firstTextBaseline) {
            Text("Your taste").textStyle(.title2).foregroundStyle(.textPrimary)
            Spacer()
            Text(coldStart ? "from your bar" : "from 9 drinks you made")
              .textStyle(.meta).foregroundStyle(.textSecondary)
          }
          TasteBars(taste: profile)
          if coldStart { favourites }
        }
        .padding(Theme.Space.l)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.surface).fill(Color.dsSurface))
        SectionHeader("You'd like").padding(.top, Theme.Space.s)
        VStack(spacing: 0) {
          ForEach(
            MockTaste.similar(
              to: Fixtures.recipe(coldStart ? "iba.daiquiri" : "iba.boulevardier"),
              in: Fixtures.library.recipes, limit: 3),
            id: \.id
          ) { MockDrinkRow(drink: MockBar.drink($0.id), showsCoverage: false) }
        }
        SectionHeader("Buy next").padding(.top, Theme.Space.l)
        buyRow("Soda water", "+2 you'd like", "Americano, John Collins")
        buyRow("Rye whiskey", "No substitute needed", "Manhattan")
        buyRow("Tequila", "+1", "Margarita")
      }
      .padding(.horizontal, Theme.Space.textInset)
      .padding(.top, Theme.Space.s)
      .padding(.bottom, Theme.Space.section)
    }
    .scrollIndicators(.hidden)
    .background(Color.dsBackground)
    .mockLabel(coldStart ? "J6·B day one" : "J6·B explore")
  }

  /// One tap each, as many as you like: the profile moves as you tap.
  private var favourites: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      Text("Tap drinks you already love").textStyle(.label).foregroundStyle(.textPrimary)
        .padding(.top, Theme.Space.s)
      ScrollView(.horizontal) {
        HStack(spacing: Theme.Space.s) {
          ForEach(
            ["Negroni", "Daiquiri", "Old Fashioned", "Margarita", "Mojito", "Espresso Martini"],
            id: \.self
          ) { name in
            TagChip(name, isSelected: name == "Daiquiri") {}
          }
        }
      }
      .scrollIndicators(.hidden)
    }
  }

  private func buyRow(_ bottle: String, _ gain: String, _ drinks: String) -> some View {
    HStack(spacing: Theme.Space.m) {
      VStack(alignment: .leading, spacing: 3) {
        HStack(alignment: .firstTextBaseline) {
          Text(bottle).textStyle(.ingredient).foregroundStyle(.textPrimary)
          Text(gain).textStyle(.meta).foregroundStyle(.accent)
        }
        Text(drinks).textStyle(.meta).foregroundStyle(.textSecondary).lineLimit(1)
      }
      Spacer()
      GlassIconButton("Add \(bottle) to shopping list", systemImage: "cart.badge.plus", size: 36) {}
    }
    .padding(.vertical, Theme.Space.s)
    .overlay(alignment: .bottom) { Rectangle().fill(Color.hairline).frame(height: 0.5) }
  }
}

/// `IngredientRow` with a caption that can carry the swap glyph ("⇆ Bourbon for rye whiskey"),
/// as #121's `IngredientRow.Status` does.
struct MockIngredientRow: View {
  let name: String
  let quantity: String
  let unit: String?
  let caption: Text?
  var spoken: String?
  var isMissing = false
  var showsDivider = true

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.m) {
      VStack(alignment: .leading, spacing: Theme.Space.xxs) {
        Text(name).textStyle(.ingredient)
          .foregroundStyle(isMissing ? Color.textSecondary : Color.textPrimary)
        if let caption {
          caption.textStyle(.meta).foregroundStyle(.textSecondary)
            .accessibilityLabel(spoken.map { Text($0) } ?? caption)
        }
      }
      Spacer(minLength: Theme.Space.s)
      HStack(alignment: .firstTextBaseline, spacing: 3) {
        Text(quantity).textStyle(.quantity).foregroundStyle(.accent)
        if let unit { Text(unit).textStyle(.unit).foregroundStyle(.textTertiary) }
      }
    }
    .padding(.vertical, Theme.Space.m)
    .overlay(alignment: .bottom) {
      if showsDivider { Rectangle().fill(Color.hairline).frame(height: 0.5) }
    }
    .accessibilityElement(children: .combine)
  }
}
