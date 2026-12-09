import SwiftUI

struct BookArtGallery: View {
  private static let swatchWidth: CGFloat = 96
  private static let swatchHeight: CGFloat = 114
  static let requests = BookMaterial.allCases.map {
    BookTextureRequest(material: $0, width: swatchWidth, height: swatchHeight)
  }

  var body: some View {
    BookTextureScope(requests: Self.requests) { textures in
      gallery(textures)
    }
  }

  private func gallery(_ textures: BookTextures) -> some View {
    GalleryScroll(title: "Book art") {
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Material swatches")
        LazyVGrid(
          columns: [
            GridItem(
              .adaptive(minimum: Self.swatchWidth + 2 * Theme.Space.s, maximum: 156),
              spacing: Theme.Space.s)
          ],
          spacing: Theme.Space.m
        ) {
          ForEach(BookMaterial.allCases) { material in
            VStack(spacing: Theme.Space.xs) {
              textures.material(material, swatch: true)
                .frame(width: Self.swatchWidth, height: Self.swatchHeight)
                .blendMode(material == .pageBorder ? .screen : .normal)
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
