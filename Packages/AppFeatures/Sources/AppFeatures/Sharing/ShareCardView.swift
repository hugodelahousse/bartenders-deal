import RecipeKit
import SwiftUI

/// The link preview image (og:image, 1200×630) for a share: the drink's art and its spec at a
/// glance, or a book's first drinks. The app renders it and uploads it with the share, so link
/// previews show the same art as the app.
struct ShareCardView: View {
  let subject: ShareContent.Subject
  var sharedBy: String?
  var volumeUnit: VolumeUnit = .ml
  private var preparedArt: [RecipeID: PreparedArt]?

  static let size = CGSize(width: 1200, height: 630)
  private static let tileSpacing: CGFloat = 4

  init(subject: ShareContent.Subject, sharedBy: String? = nil, volumeUnit: VolumeUnit = .ml) {
    self.subject = subject
    self.sharedBy = sharedBy
    self.volumeUnit = volumeUnit
  }

  var body: some View {
    HStack(spacing: 0) {
      art
        .frame(width: Self.size.height, height: Self.size.height)
        .clipped()
        .overlay(alignment: .trailing) {
          // The art falls to black at its edges; blend it into the text side.
          LinearGradient(
            colors: [.clear, Palette.black.color], startPoint: .leading, endPoint: .trailing
          )
          .frame(width: 120)
        }
      text
        .padding(.leading, 24)
        .padding(.trailing, 64)
        .padding(.vertical, 56)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    .frame(width: Self.size.width, height: Self.size.height)
    .background(Palette.black.color)
    .environment(\.colorScheme, .dark)
  }

  @ViewBuilder private var art: some View {
    let recipes = artRecipes
    if recipes.count == 1, let recipe = recipes.first {
      tile(recipe)
    } else if !recipes.isEmpty {
      let columns = Array(repeating: GridItem(.flexible(), spacing: Self.tileSpacing), count: 2)
      LazyVGrid(columns: columns, spacing: Self.tileSpacing) {
        ForEach(recipes) { recipe in
          tile(recipe)
            .frame(height: (Self.size.height - Self.tileSpacing) / 2)
            .clipped()
        }
      }
    }
  }

  private var artRecipes: [Recipe] {
    switch subject {
    case .recipe(let recipe): [recipe]
    case .book(_, let recipes): Array(recipes.prefix(recipes.count >= 4 ? 4 : 1))
    }
  }

  @ViewBuilder private func tile(_ recipe: Recipe) -> some View {
    if let preparedArt {
      switch preparedArt[recipe.id] {
      case .painted(let image):
        GeometryReader { proxy in
          let rect = CocktailIllustration.layout(
            imageSize: CocktailIllustration.masterSize, in: proxy.size)
          Color.black.overlay(alignment: .topLeading) {
            Image(uiImage: image)
              .resizable()
              .frame(width: rect.width, height: rect.height)
              .offset(x: rect.minX, y: rect.minY)
          }
        }
        .clipped()
      case .fallback(let art):
        PlaceholderArtView(art: art)
      case nil:
        Color.black
      }
    } else {
      ArtworkView(.recipe(recipe))
    }
  }

  private enum PreparedArt {
    case painted(UIImage)
    case fallback(PlaceholderArt)
  }

  @ViewBuilder private var text: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(eyebrow.uppercased())
        .font(.system(size: 24, weight: .semibold))
        .tracking(2.4)
        .foregroundStyle(Palette.tungsten.color)
        .lineLimit(1)
        .padding(.bottom, 14)
      Text(title)
        .font(.system(size: 76, weight: .semibold, design: .serif))
        .foregroundStyle(Palette.text.color)
        .lineLimit(2)
        .minimumScaleFactor(0.6)
        .padding(.bottom, 28)
      VStack(alignment: .leading, spacing: 10) {
        ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
          HStack(alignment: .firstTextBaseline, spacing: 14) {
            if !line.lead.isEmpty {
              Text(line.lead)
                .foregroundStyle(Palette.tungsten.color)
                .monospacedDigit()
            }
            Text(line.text).foregroundStyle(Palette.text.color.opacity(0.85))
          }
          .font(.system(size: 30, weight: .regular))
          .lineLimit(1)
        }
      }
      Spacer(minLength: 0)
      Text(footer)
        .font(.system(size: 20, weight: .bold))
        .tracking(3)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .foregroundStyle(Palette.text.color.opacity(0.45))
    }
  }

  /// "SHARED BY SAM · BARTENDERS DEAL"
  private var footer: String {
    let app = "BARTENDERS DEAL"
    guard let name = SharePayload.displayName(sharedBy) else { return app }
    return "SHARED BY \(name.uppercased()) · \(app)"
  }

  private var title: String {
    switch subject {
    case .recipe(let recipe): recipe.name
    case .book(let title, _): title
    }
  }

  private var eyebrow: String {
    switch subject {
    case .recipe(let recipe): RecipeDetailText.eyebrow(recipe)
    case .book(_, let recipes): ShareText.count(recipes.count)
    }
  }

  private struct Line {
    var lead: String
    var text: String
  }

  /// Up to five lines of ingredients with their amounts, or four of a book's drinks.
  private var lines: [Line] {
    let all: [Line]
    switch subject {
    case .recipe(let recipe):
      all = recipe.mixIngredients.map {
        Line(lead: ShareText.quantity($0, volumeUnit: volumeUnit), text: $0.name)
      }
    case .book(_, let recipes):
      all = recipes.map { Line(lead: "", text: $0.name) }
    }
    // A book's title ("Sam's Cocktail Book") often takes two lines: leave room for the footer.
    let limit = if case .book = subject { 4 } else { 5 }
    guard all.count > limit else { return all }
    return Array(all.prefix(limit - 1)) + [Line(lead: "", text: "+ \(all.count - limit + 1) more")]
  }
}

extension ShareCardView {
  /// The card as JPEG bytes for upload (≈100–200 KB).
  @MainActor func jpegData() async -> Data? {
    let scale: CGFloat = 1
    let recipes = artRecipes
    let side = recipes.count == 4 ? (Self.size.height - Self.tileSpacing) / 2 : Self.size.height
    let crop = CocktailIllustration.layout(
      imageSize: CocktailIllustration.masterSize, in: CGSize(width: side, height: side))
    var art: [RecipeID: PreparedArt] = [:]
    for recipe in recipes where art[recipe.id] == nil {
      guard case .illustration(let name, let fallback) = Artwork.recipe(recipe) else { continue }
      if let request = CocktailThumbnails.Request(name: name, drawnSize: crop.size, scale: scale),
        let image = await CocktailThumbnails.load(request)
      {
        art[recipe.id] = .painted(image)
      } else {
        art[recipe.id] = .fallback(fallback.art)
      }
      guard !Task.isCancelled else { return nil }
    }
    var card = self
    card.preparedArt = art
    let renderer = ImageRenderer(content: card)
    renderer.scale = scale
    renderer.proposedSize = .init(Self.size)
    return renderer.uiImage?.jpegData(compressionQuality: 0.82)
  }
}

/// `share-card/*` routes: the 1200×630 card scaled down to the screen width.
struct ShareCardRoute: View {
  let subject: ShareContent.Subject
  var sharedBy: String?

  init(_ subject: ShareContent.Subject, sharedBy: String? = nil) {
    self.subject = subject
    self.sharedBy = sharedBy
  }

  var body: some View {
    GeometryReader { proxy in
      let scale = proxy.size.width / ShareCardView.size.width
      ShareCardView(subject: subject, sharedBy: sharedBy)
        .scaleEffect(scale, anchor: .topLeading)
        .frame(
          width: proxy.size.width, height: ShareCardView.size.height * scale, alignment: .topLeading
        )
        .frame(maxHeight: .infinity)
    }
    .background(Color.dsBackground)
  }
}

/// `share/name-*` routes: the display-name prompt over recipe detail, first share (`pending`) or
/// edited from the share menu. Offline client, throwaway defaults: nothing is uploaded or kept.
struct SharingNameRoute: View {
  @State private var sharer: Sharer
  let pending: ShareRequest?

  init(pending: ShareRequest?, name: String? = nil) {
    let suite = "routes.sharing-name"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    defaults.set(name, forKey: Sharer.nameKey)
    _sharer = State(initialValue: Sharer(client: OfflineShareClient(), defaults: defaults))
    self.pending = pending
  }

  var body: some View {
    DetailRoute("iba.negroni")
      .environment(\.sharer, sharer)
      .shareAlerts(sharer)
      .task {
        if let pending {
          await sharer.share(pending, volumeUnit: .ml)
        } else {
          sharer.editDisplayName()
        }
      }
  }
}

/// A `ShareClient` that never connects (routes).
struct OfflineShareClient: ShareClient {
  func create(payload: SharePayload, preview: SharePreviewText, card: Data?) async throws -> URL {
    throw URLError(.notConnectedToInternet)
  }

  func payload(id: String) async throws -> SharePayload { throw ShareClientError.notFound }
}
