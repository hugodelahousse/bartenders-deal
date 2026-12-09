import RecipeKit
import SwiftUI

/// The link preview image (og:image, 1200×630) for a share: the drink's art and its spec at a
/// glance, or a book's first drinks. The app renders it and uploads it with the share, so link
/// previews show the same art as the app.
struct ShareCardView: View {
  let subject: ShareContent.Subject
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
      Text("BARTENDERS DEAL")
        .font(.system(size: 20, weight: .bold))
        .tracking(4)
        .foregroundStyle(Palette.text.color.opacity(0.45))
    }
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

  /// Up to five lines: ingredients with their amounts, or a book's drinks.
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
    guard all.count > 5 else { return all }
    return Array(all.prefix(4)) + [Line(lead: "", text: "+ \(all.count - 4) more")]
  }
}

extension ShareCardView {
  /// The card as JPEG bytes for upload (≈100–200 KB).
  @MainActor func jpegData() -> Data? {
    let renderer = ImageRenderer(content: self)
    renderer.scale = 1
    renderer.proposedSize = .init(Self.size)
    return renderer.uiImage?.jpegData(compressionQuality: 0.82)
  }
}

/// `share-card/*` routes: the 1200×630 card scaled down to the screen width.
struct ShareCardRoute: View {
  let subject: ShareContent.Subject

  init(_ subject: ShareContent.Subject) { self.subject = subject }

  var body: some View {
    GeometryReader { proxy in
      let scale = proxy.size.width / ShareCardView.size.width
      ShareCardView(subject: subject)
        .scaleEffect(scale, anchor: .topLeading)
        .frame(
          width: proxy.size.width, height: ShareCardView.size.height * scale, alignment: .topLeading
        )
        .frame(maxHeight: .infinity)
    }
    .background(Color.dsBackground)
  }
}
