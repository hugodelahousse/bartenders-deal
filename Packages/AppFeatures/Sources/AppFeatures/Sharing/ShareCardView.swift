import RecipeKit
import SwiftUI

/// The link preview image (1200×630) the app attaches to a share for Messages and the share sheet:
/// the drink's art and its spec at a glance, or a book's first drinks. Everywhere else the website
/// draws its own from the share (web/share-worker, `drawings.ts`).
struct ShareCardView: View {
  let subject: ShareContent.Subject
  var sharedBy: String?
  var volumeUnit: VolumeUnit = .ml

  static let size = CGSize(width: 1200, height: 630)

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
    // Captured with ImageRenderer, which can't wait for plates to load in the background.
    .environment(\.plateRendersSynchronously, true)
  }

  @ViewBuilder private var art: some View {
    switch subject {
    case .recipe(let recipe):
      ArtworkView(.recipe(recipe))
    case .book(_, let recipes):
      let tiles = Array(recipes.prefix(4))
      let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 2)
      if tiles.count < 4, let first = tiles.first {
        ArtworkView(.recipe(first))
      } else {
        LazyVGrid(columns: columns, spacing: 4) {
          ForEach(tiles) { recipe in
            ArtworkView(.recipe(recipe))
              .frame(height: (Self.size.height - 4) / 2)
              .clipped()
          }
        }
      }
    }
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

  /// "SHARED BY SAM · LAST WORD"
  private var footer: String {
    let app = "LAST WORD"
    guard let name = SharePayload.displayName(sharedBy) else { return app }
    return String(
      localized: "SHARED BY \(name.uppercased()) · \(app)",
      comment: "Footer of a shared recipe's preview image: who shared it, then the app's name")
  }

  private var title: String {
    switch subject {
    case .recipe(let recipe): recipe.shownName()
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
      let quantities = RecipeQuantities(recipe, volumeUnit: volumeUnit)
      all = recipe.mixIngredients.map {
        let q = quantities[$0]
        return Line(lead: q.topUpGuide.map { "≈\($0)" } ?? q.text, text: $0.name)
      }
    case .book(_, let recipes):
      all = recipes.map { Line(lead: "", text: $0.name) }
    }
    // A book's title ("Sam's Favorites") often takes two lines: leave room for the footer.
    let limit = if case .book = subject { 4 } else { 5 }
    guard all.count > limit else { return all }
    let more = String(
      localized: "+ \(all.count - limit + 1) more", comment: "Last line of a list: how many others")
    return Array(all.prefix(limit - 1)) + [Line(lead: "", text: more)]
  }
}

extension ShareCardView {
  /// The card as JPEG bytes (≈100–200 KB).
  @MainActor func jpegData() -> Data? {
    let renderer = ImageRenderer(content: self)
    renderer.scale = 1
    renderer.proposedSize = .init(Self.size)
    return renderer.uiImage?.jpegData(compressionQuality: 0.82)
  }
}

#if DEBUG || AUTOMATION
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
  func create(payload: SharePayload, preview: SharePreviewText) async throws -> URL {
    throw URLError(.notConnectedToInternet)
  }

  func payload(id: String) async throws -> SharePayload { throw ShareClientError.notFound }
}
#endif
