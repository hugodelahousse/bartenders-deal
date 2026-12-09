import RecipeKit
import SwiftUI
import UIKit

enum BookMaterial: String, CaseIterable, Identifiable {
  case coverFront = "cover-front"
  case coverSpine = "cover-spine"
  case pagePaper = "page-paper"
  case foreEdge = "fore-edge"
  case endpaper
  case ribbon

  var id: Self { self }

  var title: String {
    switch self {
    case .coverFront: "Front cover"
    case .coverSpine: "Spine"
    case .pagePaper: "Page paper"
    case .foreEdge: "Fore-edge"
    case .endpaper: "Endpaper"
    case .ribbon: "Ribbon"
    }
  }

  var image: UIImage? { UIImage(named: rawValue, in: .module, with: nil) }
}

struct BookArtGallery: View {
  let recipe: Recipe

  var body: some View {
    GalleryScroll(title: "Book art") {
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Assembled study")
        mockPage
      }
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Material swatches")
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: 92, maximum: 156), spacing: Theme.Space.s)],
          spacing: Theme.Space.m
        ) {
          ForEach(BookMaterial.allCases) { material in
            VStack(spacing: Theme.Space.xs) {
              BookMaterialView(material: material, swatch: true)
                .frame(height: 55)
                .frame(maxWidth: .infinity)
                .padding(Theme.Space.s)
                .background(.hairline, in: .rect(cornerRadius: 6))
              Text(material.title).textStyle(.meta)
                .foregroundStyle(.textSecondary)
            }
          }
        }
      }
    }
  }

  private var mockPage: some View {
    VStack(spacing: 0) {
      page
      BookMaterialView(material: .foreEdge)
        .frame(height: 12)
    }
    .padding(4)
    .background { BookMaterialView(material: .endpaper) }
    .padding(6)
    .background { BookMaterialView(material: .coverFront) }
    .padding(.leading, 18)
    .background(alignment: .leading) {
      BookMaterialView(material: .coverSpine).frame(width: 18)
    }
    .clipShape(.rect(cornerRadius: 8))
    .overlay(alignment: .bottomTrailing) {
      BookMaterialView(material: .ribbon)
        .frame(width: 12, height: 60)
        .offset(x: -30, y: 13)
    }
    .padding(.bottom, 13)
  }

  private var page: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      Text(recipe.name).textStyle(.display).accessibilityAddTraits(.isHeader)
      Text(recipe.summary).textStyle(.body)
      VStack(alignment: .leading, spacing: Theme.Space.xs) {
        ForEach(recipe.ingredients.indices, id: \.self) { index in
          Text(RecipeFormatting.line(recipe.ingredients[index]))
            .textStyle(.ingredient)
            .foregroundStyle(Color(red: 0.33, green: 0.16, blue: 0.07))
            .shadow(color: .accent.opacity(0.48), radius: 3)
        }
      }
    }
    .foregroundStyle(Color(red: 0.16, green: 0.11, blue: 0.08))
    .padding(Theme.Space.xxxl)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background { BookMaterialView(material: .pagePaper) }
  }
}

private struct BookMaterialView: View {
  let material: BookMaterial
  var swatch = false

  var body: some View {
    if let source = material.image {
      if swatch {
        Image(uiImage: source).resizable().scaledToFit().accessibilityHidden(true)
      } else {
        Image(uiImage: source)
          .resizable(
            capInsets: .init(
              top: source.capInsets.top, leading: source.capInsets.left,
              bottom: source.capInsets.bottom, trailing: source.capInsets.right
            ), resizingMode: .stretch
          )
          .accessibilityHidden(true)
      }
    }
  }
}
