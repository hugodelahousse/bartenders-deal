import RecipeKit
import SwiftUI

struct BookView: View {
  private struct Turn {
    let direction: BookPageState.Direction
    var progress: Double
  }

  private let recipes: [Recipe]
  private let animatesGlow: Bool
  @State private var pages: BookPageState
  @State private var turn: Turn?
  @State private var settling: UUID?
  @State private var openingCover = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.bookTurnProbe) private var bookTurnProbe

  init(recipes: [Recipe], start: BookPageState.Start = .cover, animatesGlow: Bool = true) {
    self.recipes = recipes
    self.animatesGlow = animatesGlow
    _pages = State(initialValue: .init(recipeIDs: recipes.map(\.id), start: start))
  }

  var body: some View {
    VStack(spacing: Theme.Space.m) {
      if pages.isOpen {
        header
      }
      GeometryReader { geometry in
        let width = min(geometry.size.width, 460)
        Group {
          if pages.isOpen {
            readingSurface
              .simultaneousGesture(pageDrag(width: width))
          } else {
            closedBook
          }
        }
        .frame(width: width)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
      if pages.isOpen {
        controls
      }
    }
    .padding(.horizontal, Theme.Space.gutter)
    .padding(.vertical, Theme.Space.m)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.dsBackground.ignoresSafeArea())
    .onChange(of: recipes.map(\.id)) { _, ids in
      pages.updateRecipes(ids)
      turn = nil
      settling = nil
      openingCover = false
    }
    .onChange(of: bookTurnProbe?.request) {
      guard let bookTurnProbe, bookTurnProbe.request > 0 else { return }
      requestTurn(bookTurnProbe.direction)
    }
  }

  private var header: some View {
    Text("My Book")
      .textStyle(.eyebrow)
      .foregroundStyle(.accent)
      .accessibilityAddTraits(.isHeader)
  }

  private var closedBook: some View {
    let empty = recipes.isEmpty
    return VStack(spacing: Theme.Space.l) {
      ZStack {
        if openingCover, let recipe = recipe(pages.currentID) {
          page(recipe, glow: false)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
        }
        if empty {
          cover.accessibilityHidden(true)
        } else {
          Button(action: openBook) {
            cover
          }
          .buttonStyle(.plain)
          .rotation3DEffect(
            .degrees(openingCover && !reduceMotion ? -90 : 0),
            axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.45
          )
          .opacity(openingCover && reduceMotion ? 0 : 1)
          .disabled(openingCover)
          .accessibilityLabel("Open My Book")
          .accessibilityIdentifier("book.open")
        }
      }
      .frame(maxWidth: 330, maxHeight: 490)
      .aspectRatio(0.72, contentMode: .fit)
      if empty {
        Text("My Book is empty")
          .textStyle(.title)
          .accessibilityAddTraits(.isHeader)
        Text("Add drinks from their recipe details to start your book.")
          .textStyle(.body)
          .foregroundStyle(.textSecondary)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: 280)
      } else {
        Text("Open book")
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          .accessibilityHidden(true)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .transition(.opacity)
  }

  private func openBook() {
    guard !openingCover else { return }
    withAnimation(Theme.Motion.resolve(.easeInOut(duration: 0.42), reduceMotion: reduceMotion)) {
      openingCover = true
    } completion: {
      guard openingCover else { return }
      pages.open()
      openingCover = false
    }
  }

  private var cover: some View {
    BookCover()
      .background(alignment: .bottomTrailing) {
        pageEdges.offset(x: 5, y: 6)
      }
  }

  private var readingSurface: some View {
    let current = recipe(pages.currentID)
    let adjacent = turn.flatMap { recipe(pages.neighbor($0.direction)) }
    return ZStack {
      if let current {
        ForEach([current] + (adjacent.map { [$0] } ?? [])) { recipe in
          let isCurrent = recipe.id == current.id
          page(recipe, glow: isCurrent && turn == nil && (animatesGlow || bookTurnProbe != nil))
            .rotation3DEffect(
              .degrees(pageAngle(isCurrent: isCurrent)),
              axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.45
            )
            .opacity(pageOpacity(isCurrent: isCurrent))
            .zIndex(isCurrent == (turn?.direction != .previous) ? 1 : 0)
            .accessibilityHidden(!isCurrent)
            .allowsHitTesting(isCurrent && turn == nil)
        }
      }
    }
    .background(alignment: .bottomTrailing) {
      pageEdges.offset(x: 5, y: 6)
    }
    .accessibilityElement(children: .contain)
    .accessibilityActions {
      if pages.neighbor(.previous) != nil {
        Button("Previous page") { requestTurn(.previous) }
      }
      if pages.neighbor(.next) != nil {
        Button("Next page") { requestTurn(.next) }
      }
    }
    .transition(.opacity)
  }

  private func page(_ recipe: Recipe, glow: Bool) -> some View {
    BookPageView(recipe: recipe, animatesGlow: glow)
      .clipShape(.rect(cornerRadius: 10))
      .overlay(alignment: .leading) {
        LinearGradient(
          colors: [.black.opacity(0.72), .accent.opacity(0.22), .clear],
          startPoint: .leading, endPoint: .trailing
        )
        .frame(width: 15)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
      }
      .overlay {
        RoundedRectangle(cornerRadius: 10)
          .strokeBorder(
            LinearGradient(
              colors: [.accent.opacity(0.43), .hairline],
              startPoint: .topLeading, endPoint: .bottomTrailing
            )
          )
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
  }

  private var pageEdges: some View {
    RoundedRectangle(cornerRadius: 10)
      .fill(
        LinearGradient(
          colors: [.accent.opacity(0.5), .dsSurface, .accent.opacity(0.3)],
          startPoint: .topLeading, endPoint: .bottomTrailing
        )
      )
      .overlay(alignment: .bottom) {
        VStack(spacing: 1) {
          ForEach(0..<3) { _ in Rectangle().fill(.black.opacity(0.5)).frame(height: 1) }
        }
        .padding(.horizontal, Theme.Space.s)
      }
      .allowsHitTesting(false)
      .accessibilityHidden(true)
  }

  private var controls: some View {
    HStack {
      pageButton(.previous, label: "Previous page", symbol: "chevron.left", id: "book.previous")
      Spacer()
      Text("\(pages.index + 1) / \(pages.recipeIDs.count)")
        .textStyle(.meta)
        .monospacedDigit()
        .foregroundStyle(.textSecondary)
        .accessibilityLabel("Page \(pages.index + 1) of \(pages.recipeIDs.count)")
      Spacer()
      pageButton(.next, label: "Next page", symbol: "chevron.right", id: "book.next")
    }
    .frame(maxWidth: 460)
  }

  private func pageButton(
    _ direction: BookPageState.Direction, label: LocalizedStringKey, symbol: String, id: String
  ) -> some View {
    Button {
      requestTurn(direction)
    } label: {
      Image(systemName: symbol)
        .font(.body.weight(.semibold))
        .foregroundStyle(pages.neighbor(direction) == nil ? Color.textTertiary : Color.accent)
        .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
        .background(Color.dsSurface, in: .circle)
        .contentShape(.circle)
    }
    .buttonStyle(.plain)
    .disabled(pages.neighbor(direction) == nil || settling != nil)
    .accessibilityLabel(Text(label))
    .accessibilityIdentifier(id)
  }

  private func recipe(_ id: RecipeID?) -> Recipe? {
    recipes.first { $0.id == id }
  }

  private func pageAngle(isCurrent: Bool) -> Double {
    guard let turn, !reduceMotion else { return 0 }
    switch turn.direction {
    case .next: return isCurrent ? -90 * turn.progress : 0
    case .previous: return isCurrent ? 0 : -90 * (1 - turn.progress)
    }
  }

  private func pageOpacity(isCurrent: Bool) -> Double {
    guard let turn, reduceMotion else { return 1 }
    return isCurrent ? 1 - turn.progress : turn.progress
  }

  private func pageDrag(width: CGFloat) -> some Gesture {
    DragGesture(minimumDistance: 15)
      .onChanged { value in
        guard settling == nil, width > 0 else { return }
        let x = value.translation.width
        guard turn != nil || abs(x) > abs(value.translation.height) * 1.25 else { return }
        let direction: BookPageState.Direction = x < 0 ? .next : .previous
        turn = pages.neighbor(direction).map { _ in
          Turn(direction: direction, progress: min(abs(x) / width, 1))
        }
      }
      .onEnded { value in
        guard let turn, settling == nil else { return }
        let predicted = width > 0 ? value.predictedEndTranslation.width / width : 0
        let signed = turn.direction == .next ? -predicted : predicted
        settle(commit: pages.shouldSnap(turn.direction, progress: max(turn.progress, signed)))
      }
  }

  private func requestTurn(_ direction: BookPageState.Direction) {
    guard pages.neighbor(direction) != nil, turn == nil, settling == nil else { return }
    turn = Turn(direction: direction, progress: 0)
    Task { @MainActor in
      // Mount the incoming live page before animating its hinge.
      try? await Task.sleep(for: .milliseconds(25))
      guard turn?.direction == direction, settling == nil else { return }
      settle(commit: true)
    }
  }

  private func settle(commit: Bool) {
    guard let direction = turn?.direction else { return }
    let token = UUID()
    settling = token
    withAnimation(Theme.Motion.resolve(.easeInOut(duration: 0.34), reduceMotion: reduceMotion)) {
      turn?.progress = commit ? 1 : 0
    } completion: {
      guard settling == token else { return }
      if commit {
        pages.turn(direction)
        bookTurnProbe?.didTurn()
      }
      turn = nil
      settling = nil
    }
  }
}

private struct BookCover: View {
  var body: some View {
    VStack(spacing: Theme.Space.l) {
      Image(systemName: "sparkles")
        .font(.title)
      Text("MY COCKTAILS")
        .textStyle(.eyebrow)
      Text("My Book")
        .textStyle(.display)
        .foregroundStyle(.textPrimary)
        .minimumScaleFactor(0.55)
        .lineLimit(2)
      Image(systemName: "diamond")
        .font(.footnote)
    }
    .foregroundStyle(.accent)
    .multilineTextAlignment(.center)
    .padding(Theme.Space.xxl)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background { BookMaterials.cover }
    .overlay(alignment: .leading) {
      LinearGradient(
        colors: [.black.opacity(0.68), .accent.opacity(0.25), .clear],
        startPoint: .leading, endPoint: .trailing
      )
      .frame(width: 24)
      .allowsHitTesting(false)
    }
    .overlay {
      RoundedRectangle(cornerRadius: 10)
        .strokeBorder(.accent.opacity(0.5))
      RoundedRectangle(cornerRadius: 5)
        .strokeBorder(.accent.opacity(0.3))
        .padding(Theme.Space.m)
        .padding(.leading, Theme.Space.xs)
    }
    .clipShape(.rect(cornerRadius: 10))
  }
}
