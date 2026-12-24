import RecipeKit
import SwiftUI

/// What someone shared, before it touches the library: the recipe (or the book's list), what's
/// new, and one button to add it.
struct ShareImportView: View {
  @State var model: ShareImportModel
  @State private var opened: Recipe?
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @AppStorage(VolumeUnit.storageKey) private var volumeUnit = VolumeUnit.localeDefault

  var body: some View {
    NavigationStack {
      content
        .background(Color.dsBackground)
        .toolbar {
          ToolbarItem(placement: .topBarLeading) {
            Button("Close", systemImage: "xmark") { dismiss() }
              .accessibilityIdentifier("import.close")
          }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $opened) { RecipeDetailView(recipe: $0) }
    }
    .environment(model.library)
    .environment(\.recipeBook, model.library.book)
    .task { await model.load() }
    .screenshotPending(isLoading)
  }

  private var isLoading: Bool {
    if case .loading = model.phase { true } else { false }
  }

  @ViewBuilder private var content: some View {
    switch model.phase {
    case .loading:
      ProgressView("Opening link…")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    case .failed(let message):
      EmptyState(String(localized: "Can't Open This Link"), message: message)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    case .ready(let plan), .imported(let plan, _):
      ScrollView {
        if plan.payload.kind == .book {
          book(plan)
        } else if let item = plan.items.first {
          recipe(item)
        }
      }
      .scrollIndicators(.hidden)
      .ignoresSafeArea(edges: plan.payload.kind == .recipe ? .top : [])
      .safeAreaInset(edge: .bottom) { actions(plan) }
    }
  }

  private var isImported: Bool {
    if case .imported = model.phase { true } else { false }
  }

  // MARK: Recipe

  private func recipe(_ item: ShareImportPlan.Item) -> some View {
    let recipe = item.recipe
    let quantities = RecipeQuantities(recipe, volumeUnit: volumeUnit)
    return VStack(alignment: .leading, spacing: 0) {
      RecipeHeader(
        recipe.name, artwork: .recipe(recipe),
        eyebrow: ShareText.sharedBy(model.payload?.sharedBy),
        description: recipe.summary.isEmpty ? nil : recipe.shownSummary())
      status(item)
        .padding(.horizontal, Theme.Space.textInset)
        .padding(.top, Theme.Space.l)
      VStack(alignment: .leading, spacing: 0) {
        SectionHeader(
          String(localized: "Ingredients", comment: "Section of a recipe: what goes in it"),
          eyebrow: RecipeDetailText.eyebrow(recipe)
        )
        .padding(.bottom, Theme.Space.xs)
        ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { index, ingredient in
          let quantity = quantities[ingredient]
          IngredientRow(
            ingredient.shownName(), quantity: quantity.quantity, unit: quantity.unit,
            note: ingredient.isGarnish
              ? String(localized: "Garnish", comment: "Note on an ingredient row: it's the garnish")
              : RecipeDetailText.note(ingredient, quantity: quantity),
            showsDivider: index < recipe.ingredients.count - 1)
        }
      }
      .padding(.horizontal, Theme.Space.textInset)
      .padding(.top, Theme.Space.xl)
    }
    .padding(.bottom, Theme.Space.xxl)
  }

  // MARK: Book

  private func book(_ plan: ShareImportPlan) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(ShareText.sharedBy(plan.payload.sharedBy).uppercased())
        .textStyle(.eyebrow)
        .foregroundStyle(.accent)
        .padding(.bottom, Theme.Space.xs)
      Text(plan.payload.book?.title ?? ShareText.bookTitle(by: plan.payload.sharedBy))
        .textStyle(.title)
        .foregroundStyle(.textPrimary)
        .accessibilityAddTraits(.isHeader)
      Text(bookSummary(plan))
        .textStyle(.body)
        .foregroundStyle(.textSecondary)
        .padding(.top, Theme.Space.s)
        .padding(.bottom, Theme.Space.l)
      ForEach(Array(plan.items.enumerated()), id: \.element.id) { index, item in
        bookRow(item, showsDivider: index < plan.items.count - 1)
      }
    }
    .padding(.horizontal, Theme.Space.textInset)
    .padding(.top, Theme.Space.m)
    .padding(.bottom, Theme.Space.xxl)
  }

  private func bookSummary(_ plan: ShareImportPlan) -> String {
    if isImported {
      return String(
        localized: "\(ShareText.count(plan.items.count)) · Added to Favorites",
        comment: "Shared Favorites after adding them: how many drinks, then what happened")
    }
    let parts = [
      ShareText.count(plan.items.count),
      plan.newCount > 0
        ? String(
          localized: "\(plan.newCount) new to you",
          comment: "Shared Favorites: how many drinks aren't in your library") : nil,
      plan.updateCount > 0
        ? String(
          localized: "\(plan.updateCount) updated",
          comment: "Shared Favorites: how many drinks are newer than your copy") : nil,
    ]
    return parts.compactMap { $0 }.joined(separator: " · ")
  }

  @ViewBuilder private func bookRow(_ item: ShareImportPlan.Item, showsDivider: Bool) -> some View {
    let local = model.localRecipe(for: item)
    let row = HStack(spacing: Theme.Space.m) {
      ArtworkView(.recipeCentered(local ?? item.recipe))
        .frame(width: 56, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
      VStack(alignment: .leading, spacing: 2) {
        Text(item.recipe.name).textStyle(.label).foregroundStyle(.textPrimary)
        Text(RecipeFormatting.participle(item.recipe.technique))
          .textStyle(.meta).foregroundStyle(.textSecondary)
      }
      Spacer(minLength: Theme.Space.s)
      badge(item.status)
      if local != nil {
        Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.textTertiary)
      }
    }
    .padding(.vertical, Theme.Space.s)
    .overlay(alignment: .bottom) {
      if showsDivider { Divider().padding(.leading, 56 + Theme.Space.m) }
    }
    .contentShape(Rectangle())
    if let local {
      Button {
        opened = local
      } label: {
        row
      }.buttonStyle(.plain)
    } else {
      row
    }
  }

  @ViewBuilder private func badge(_ status: ShareImportPlan.Status) -> some View {
    let (text, isNew): (String, Bool) =
      switch status {
      case .new:
        (
          isImported
            ? String(localized: "Added", comment: "Badge on a shared drink: it was just added")
            : String(localized: "New", comment: "Badge on a shared drink: not in your library"),
          true
        )
      case .update:
        (
          isImported
            ? String(localized: "Updated", comment: "Badge on a shared drink: now up to date")
            : String(localized: "Update", comment: "Badge on a shared drink: newer than your copy"),
          true
        )
      case .inLibrary:
        (String(localized: "In library", comment: "Badge on a shared drink you have"), false)
      }
    Text(text)
      .textStyle(.meta)
      .foregroundStyle(isNew ? Color.accent : Color.textSecondary)
  }

  // MARK: Status and actions

  @ViewBuilder private func status(_ item: ShareImportPlan.Item) -> some View {
    let message: String? =
      switch (item.status, isImported) {
      case (.new, true): String(localized: "Added to My Recipes.")
      case (.update, true): String(localized: "Your copy is up to date.")
      case (.update, false):
        String(localized: "You added this before. The shared version is newer.")
      case (.inLibrary(let id), _):
        UserRecipes.isUserRecipe(id)
          ? String(localized: "Already in your recipes.")
          : String(localized: "Already in your library.")
      case (.new, false): nil
      }
    if let message {
      Label(message, systemImage: isImported ? "checkmark.circle.fill" : "info.circle")
        .textStyle(.label)
        .foregroundStyle(.textSecondary)
    }
  }

  @ViewBuilder private func actions(_ plan: ShareImportPlan) -> some View {
    VStack(spacing: Theme.Space.s) {
      switch (plan.payload.kind, model.phase) {
      case (.recipe, .imported):
        open(plan.items[0])
      case (.recipe, _):
        let item = plan.items[0]
        switch item.status {
        case .new:
          Button("Add to My Recipes") { importNow() }
            .buttonStyle(.primaryAction)
            .accessibilityIdentifier("import.add")
        case .update:
          Button("Update My Copy") { importNow() }
            .buttonStyle(.primaryAction)
            .accessibilityIdentifier("import.update")
          Button("Keep Mine") { importNow(includingUpdates: false) }
            .buttonStyle(.secondaryAction)
        case .inLibrary:
          open(item)
        }
      case (.book, .imported):
        Button("Done") { dismiss() }.buttonStyle(.primaryAction)
      case (.book, _):
        let alreadyFavorites =
          plan.isAlreadyImported
          && plan.items.allSatisfy {
            if case .inLibrary(let id) = $0.status {
              model.library.book.contains(id)
            } else {
              false
            }
          }
        Button(
          alreadyFavorites
            ? String(localized: "Already in Favorites") : String(localized: "Add to Favorites")
        ) { importNow() }
        .buttonStyle(.primaryAction)
        .disabled(alreadyFavorites)
        .accessibilityIdentifier("import.add")
      }
    }
    .padding(.horizontal, Theme.Space.gutter)
    .padding(.top, Theme.Space.m)
    .padding(.bottom, Theme.Space.s)
    .background {
      // Solid under the buttons, fading out above them so rows don't stop at a hard edge.
      VStack(spacing: 0) {
        LinearGradient(
          colors: [Color.dsBackground.opacity(0), Color.dsBackground], startPoint: .top,
          endPoint: .bottom
        )
        .frame(height: Theme.Space.xl)
        Color.dsBackground
      }
      .padding(.top, -Theme.Space.xl)
      .ignoresSafeArea(edges: .bottom)
    }
  }

  @ViewBuilder private func open(_ item: ShareImportPlan.Item) -> some View {
    if let local = model.localRecipe(for: item) {
      Button("Open Recipe") { opened = local }
        .buttonStyle(.primaryAction)
        .accessibilityIdentifier("import.open")
    }
  }

  private func importNow(includingUpdates: Bool = true) {
    withAnimation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)) {
      model.importShare(includingUpdates: includingUpdates)
    }
  }
}
