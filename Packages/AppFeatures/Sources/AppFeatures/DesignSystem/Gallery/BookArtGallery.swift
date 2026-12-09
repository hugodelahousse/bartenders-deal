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
  var body: some View {
    GalleryScroll(title: "Book art") {
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Material swatches")
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: 92, maximum: 156), spacing: Theme.Space.s)],
          spacing: Theme.Space.m
        ) {
          ForEach(BookMaterial.allCases) { material in
            VStack(spacing: Theme.Space.xs) {
              BookMaterialView(material: material, swatch: true)
                .frame(height: 114)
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

}

struct BookMaterialView: View {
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
