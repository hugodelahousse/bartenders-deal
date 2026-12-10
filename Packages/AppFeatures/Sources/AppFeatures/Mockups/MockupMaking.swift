import RecipeKit
import SwiftUI

// Journey 3, "Making it". Option A: one step per screen, read from across the counter.
// Option B: the method as a script, the current step lit in place.

// MARK: A · Entry: before you start

/// Step 0: what to get out, grouped the way you reach for it. Nothing to tick: a glance, then Start.
struct MockMakeStart: View {
  let recipe: Recipe
  @State private var servings = 1

  var body: some View {
    VStack(spacing: 0) {
      MockMakeTopBar(recipe: recipe, label: "Before you start", step: 0, servings: $servings)
      ScrollView {
        VStack(alignment: .leading, spacing: Theme.Space.xxl) {
          HStack(alignment: .top, spacing: Theme.Space.l) {
            ArtworkView(.recipeCentered(recipe))
              .frame(width: 72, height: 84)
              .clipShape(.rect(cornerRadius: Theme.Space.s))
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
              Text(
                RecipeDetailText.glass(recipe.glass) + ", "
                  + RecipeDetailText.ice(recipe.ice).lowercased()
              )
              .textStyle(.ingredient)
              .foregroundStyle(.textPrimary)
              Text("\(MockEffort.minutes(recipe)) min · \(recipe.steps.count) steps")
                .textStyle(.meta)
                .foregroundStyle(.textSecondary)
            }
          }
          group("Pour", recipe.ingredients.filter { !$0.isGarnish })
          if !recipe.garnishes.isEmpty { group("Garnish", recipe.garnishes) }
        }
        .padding(.horizontal, Theme.Space.textInset)
        .padding(.top, Theme.Space.l)
      }
      .scrollIndicators(.hidden)
      MockMakeBottomBar(primary: "Start", icon: "play.fill", showsBack: false)
    }
    .background(Color.dsBackground)
    .mockLabel("J3·A entry")
  }

  private func group(_ title: String, _ items: [RecipeIngredient]) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(title).textStyle(.eyebrow).foregroundStyle(.accent)
        .padding(.bottom, Theme.Space.xs)
      ForEach(Array(items.enumerated()), id: \.offset) { i, ingredient in
        let q = IngredientQuantity(ingredient, servings: servings, volumeUnit: .ml)
        IngredientRow(
          ingredient.name, quantity: q.quantity, unit: q.unit, note: ingredient.note,
          showsDivider: i < items.count - 1)
      }
    }
  }
}

// MARK: A · Step

/// One step, filling the screen. Quantities sit in the sentence; the next step waits below,
/// dimmed, so you know what's coming without scrolling.
struct MockMakeStep: View {
  let recipe: Recipe
  let step: Int
  @State private var servings = 1

  var body: some View {
    VStack(spacing: 0) {
      MockMakeTopBar(
        recipe: recipe, label: "Step \(step + 1) of \(recipe.steps.count)", step: step + 1,
        servings: $servings)
      ViewThatFits(in: .vertical) {
        content.frame(maxHeight: .infinity)
        ScrollView { content }.scrollIndicators(.hidden)
      }
      .frame(maxHeight: .infinity)
      MockMakeBottomBar(
        primary: step + 1 == recipe.steps.count ? "Finish" : "Next",
        icon: step + 1 == recipe.steps.count ? "checkmark" : "arrow.right", showsBack: true)
    }
    .background(Color.dsBackground)
    .mockLabel("J3·A step")
  }

  private var content: some View {
    VStack(alignment: .leading, spacing: 0) {
      Spacer(minLength: Theme.Space.l)
      Text("\(step + 1)")
        .textStyle(.stepNumber)
        .foregroundStyle(.accent)
        .padding(.bottom, Theme.Space.s)
      let pours = InlineStep.pours(recipe, step: step)
      // Up to three pours read inline; more turn the sentence into a pour list (Zombie, step 1).
      let listsPours = pours.count > 3
      InlineStep.text(
        recipe, step: step, servings: servings, size: listsPours ? 22 : textSize,
        seen: InlineStep.seen(before: step, in: recipe), quantities: !listsPours
      )
      .foregroundStyle(Color.textPrimary)
      .lineSpacing(textSize * 0.18)
      .minimumScaleFactor(0.7)
      .fixedSize(horizontal: false, vertical: true)
      if listsPours {
        VStack(spacing: 0) {
          ForEach(Array(pours.enumerated()), id: \.offset) { n, i in
            let q = IngredientQuantity(recipe.ingredients[i], servings: servings, volumeUnit: .ml)
            IngredientRow(
              recipe.ingredients[i].name, quantity: q.quantity, unit: q.unit,
              showsDivider: n < pours.count - 1)
          }
        }
        .padding(.top, Theme.Space.l)
      }
      if let timer {
        Button("\(timer) s timer", systemImage: "timer") {}
          .buttonStyle(.secondaryAction)
          .padding(.top, Theme.Space.xl)
      }
      Spacer(minLength: Theme.Space.xxl)
      if step + 1 < recipe.steps.count {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
          Text("Next").textStyle(.eyebrow).foregroundStyle(.textTertiary)
          Text(recipe.plainTextSteps[step + 1])
            .textStyle(.body)
            .foregroundStyle(.textTertiary)
            .lineLimit(2)
        }
        .padding(.bottom, Theme.Space.l)
      }
    }
    .padding(.horizontal, Theme.Space.textInset)
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// Stirring and shaking steps offer a timer: the one thing you'd otherwise count in your head.
  private var timer: Int? {
    let text = recipe.plainTextSteps[step].lowercased()
    return text.contains("stir") ? 20 : text.contains("shake") ? 12 : nil
  }

  /// Short steps get bigger: "Stir gently." should fill the space a long step would.
  private var textSize: CGFloat {
    let length = recipe.plainTextSteps[step].count
    return length < 40 ? 38 : length < 90 ? 32 : 26
  }
}

/// Close, drink and step, progress, and the servings/units capsule you can still change mid-way.
struct MockMakeTopBar: View {
  let recipe: Recipe
  let label: String
  /// 0 = before you start; 1… = the step on screen.
  let step: Int
  @Binding var servings: Int

  var body: some View {
    VStack(spacing: Theme.Space.m) {
      HStack(spacing: Theme.Space.m) {
        GlassIconButton("Leave", systemImage: "chevron.down") {}
        VStack(alignment: .leading, spacing: 1) {
          Text(recipe.name).textStyle(.label).foregroundStyle(.textPrimary)
          Text(label).textStyle(.meta).foregroundStyle(.textSecondary)
        }
        Spacer()
        Menu {
          Button("1 drink") { servings = 1 }
          Button("2 drinks") { servings = 2 }
          Divider()
          Button("ml") {}
          Button("oz") {}
        } label: {
          Text("\(servings == 1 ? "1 drink" : "\(servings) drinks") · ml")
            .textStyle(.label)
            .foregroundStyle(.textPrimary)
            .padding(.horizontal, Theme.Space.l)
            .frame(height: Theme.Size.control)
            .glassControl()
        }
      }
      HStack(spacing: 3) {
        ForEach(0..<recipe.steps.count, id: \.self) { i in
          Capsule()
            .fill(i < step ? Color.accent : Color.hairline)
            .frame(height: 3)
        }
      }
    }
    .padding(.horizontal, Theme.Space.gutter)
    .padding(.top, Theme.Space.s)
  }
}

/// Back is small and to the side; the one big target advances. Tapping the step text does too.
struct MockMakeBottomBar: View {
  let primary: String
  let icon: String
  let showsBack: Bool

  var body: some View {
    HStack(spacing: Theme.Space.m) {
      if showsBack {
        GlassIconButton("Previous step", systemImage: "chevron.backward", size: 58) {}
      }
      Button {
      } label: {
        Label(primary, systemImage: icon)
      }
      .buttonStyle(.primaryAction)
    }
    .padding(.horizontal, Theme.Space.gutter)
    .padding(.bottom, Theme.Space.s)
  }
}

// MARK: A · Finish

/// Made it: the drink, and one tap of feedback that feeds the taste profile (journey 6).
struct MockMakeDone: View {
  let recipe: Recipe

  var body: some View {
    VStack(spacing: Theme.Space.xl) {
      Spacer()
      ArtworkView(.recipeCentered(recipe))
        .frame(width: 220, height: 256)
      VStack(spacing: Theme.Space.s) {
        Text(recipe.name).textStyle(.display).foregroundStyle(.textPrimary)
        Text("Made. Cheers.").textStyle(.lede).foregroundStyle(.textSecondary)
      }
      VStack(spacing: Theme.Space.m) {
        Text("How was it?").textStyle(.eyebrow).foregroundStyle(.textTertiary)
        HStack(spacing: Theme.Space.s) {
          feedback("Again", "hand.thumbsup")
          feedback("Fine", "hand.raised")
          feedback("Not for me", "hand.thumbsdown")
        }
      }
      .padding(.top, Theme.Space.l)
      Spacer()
      HStack(spacing: Theme.Space.m) {
        Button("Add a note", systemImage: "square.and.pencil") {}
          .buttonStyle(.secondaryAction)
        Button {
        } label: {
          Text("Done")
        }
        .buttonStyle(.primaryAction)
      }
      .padding(.horizontal, Theme.Space.gutter)
      .padding(.bottom, Theme.Space.s)
    }
    .frame(maxWidth: .infinity)
    .background(Color.dsBackground)
    .mockLabel("J3·A finish")
  }

  private func feedback(_ title: String, _ symbol: String) -> some View {
    TagChip(title, systemImage: symbol, isSelected: title == "Again") {}
  }
}

// MARK: A · Live Activity

/// The Lock Screen card and the expanded island with the step's quantities inline, and the
/// compact island showing what to pour now.
struct MockMakeActivity: View {
  let recipe: Recipe
  let step: Int

  var body: some View {
    ZStack {
      LinearGradient(
        colors: [Color(rgb: 0x3A2A1C), Color(rgb: 0x120C08), .black], startPoint: .top,
        endPoint: .bottom
      )
      .ignoresSafeArea()
      VStack(spacing: Theme.Space.xl) {
        Text("9:41")
          .font(.system(size: 84, weight: .semibold, design: .rounded))
          .foregroundStyle(.white.opacity(0.85))
          .padding(.top, Theme.Space.xl)
        caption("Lock Screen")
        lockScreen
        caption("Compact island")
        compact
      }
      .padding(.horizontal, 16)
      .frame(maxHeight: .infinity, alignment: .top)
    }
    .mockLabel("J3·A activity")
  }

  private func caption(_ text: String) -> some View {
    Text(text).textStyle(.eyebrow).foregroundStyle(.white.opacity(0.5))
      .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var lockScreen: some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      HStack {
        Text(recipe.name).textStyle(.label).foregroundStyle(.textPrimary)
        Text("\(step + 1)/\(recipe.steps.count)").textStyle(.meta).foregroundStyle(
          .textSecondary)
        Spacer()
      }
      HStack(alignment: .center, spacing: Theme.Space.m) {
        InlineStep.text(recipe, step: step, size: 19)
          .foregroundStyle(Color.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
        Image(systemName: "arrow.right")
          .font(.system(size: 20, weight: .bold))
          .foregroundStyle(Color.onAction)
          .frame(width: 52, height: 52)
          .background(Circle().fill(Color.action))
      }
      HStack(spacing: 3) {
        ForEach(0..<recipe.steps.count, id: \.self) { i in
          Capsule().fill(i <= step ? Color.accent : Color.hairline).frame(height: 3)
        }
      }
    }
    .padding(Theme.Space.l)
    .background(
      RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Palette.ink.opacity(0.92).color))
  }

  /// Compact: the leading side is the glass, the trailing side what to pour right now.
  private var compact: some View {
    HStack {
      Image(systemName: "wineglass").foregroundStyle(Color.accent)
      Spacer()
      HStack(alignment: .firstTextBaseline, spacing: 2) {
        Text("30").font(TextStyle.quantity.font(size: 17)).foregroundStyle(Color.accent)
        Text("ml ×3").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.accent)
      }
    }
    .padding(.horizontal, 18)
    .frame(width: 250, height: 37)
    .background(Capsule().fill(.black))
  }
}

// MARK: B · Script

/// Option B: no separate screen. The method becomes the step mode: every step stays on screen
/// with its quantities inline, the current one large; tap a step (or Next) to move on.
struct MockMakeScript: View {
  let recipe: Recipe
  let current: Int
  @State private var servings = 1

  var body: some View {
    VStack(spacing: 0) {
      MockMakeTopBar(
        recipe: recipe, label: "Step \(current + 1) of \(recipe.steps.count)",
        step: current + 1, servings: $servings)
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(recipe.steps.indices, id: \.self) { i in
            row(i)
          }
        }
        .padding(.horizontal, Theme.Space.textInset)
        .padding(.top, Theme.Space.l)
      }
      .scrollIndicators(.hidden)
      MockMakeBottomBar(primary: "Next", icon: "arrow.right", showsBack: true)
    }
    .background(Color.dsBackground)
    .mockLabel("J3·B script")
  }

  private func row(_ i: Int) -> some View {
    let isCurrent = i == current
    return HStack(alignment: .firstTextBaseline, spacing: Theme.Space.l) {
      Group {
        if i < current {
          Image(systemName: "checkmark").font(.system(size: 18, weight: .bold))
        } else {
          Text("\(i + 1)").textStyle(.stepNumber)
        }
      }
      .foregroundStyle(isCurrent ? Color.accent : Color.textTertiary)
      .frame(minWidth: 28, alignment: .leading)
      InlineStep.text(
        recipe, step: i, servings: servings, size: isCurrent ? 30 : 19,
        seen: InlineStep.seen(before: i, in: recipe)
      )
      .foregroundStyle(isCurrent ? Color.textPrimary : Color.textTertiary)
      .lineSpacing(4)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.vertical, isCurrent ? Theme.Space.xxl : Theme.Space.l)
    .opacity(i < current ? 0.6 : 1)
    .overlay(alignment: .bottom) {
      Rectangle().fill(Color.hairline).frame(height: 0.5)
    }
  }
}
