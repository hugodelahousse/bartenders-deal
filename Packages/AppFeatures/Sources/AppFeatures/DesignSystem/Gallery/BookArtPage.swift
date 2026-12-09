import RecipeKit
import SwiftUI

struct BookArtPage: View {
  let recipe: Recipe

  private static let facingWidth: CGFloat = 24
  private static let stackWidth: CGFloat = 10
  private static let boardWidth: CGFloat = 7
  private static let bindingWidth: CGFloat = 5
  private static let ribbonWidth: CGFloat = 20
  private static let ribbonHeight: CGFloat = 100
  private static let pageAspect: CGFloat = 0.62

  private static func pageWidth(_ viewportWidth: CGFloat) -> CGFloat {
    min(max(viewportWidth - facingWidth - stackWidth - boardWidth - 4, 1), 470)
  }

  static func requests(viewportWidth: CGFloat) -> [BookTextureRequest] {
    let width = pageWidth(viewportWidth)
    let height = width / pageAspect
    return [
      .init(material: .pagePaper, width: width, height: height),
      .init(material: .coverSpine, width: bindingWidth, height: height),
      .init(material: .foreEdge, width: height, height: stackWidth),
      .init(material: .coverFront, width: boardWidth, height: height),
      .init(material: .ribbon, width: ribbonWidth, height: ribbonHeight),
    ]
  }

  var body: some View {
    GeometryReader { viewport in
      ScrollView {
        BookTextureScope(requests: Self.requests(viewportWidth: viewport.size.width)) { textures in
          spread(pageWidth: Self.pageWidth(viewport.size.width), textures: textures)
            .padding(.vertical, 22)
            .frame(maxWidth: .infinity, minHeight: viewport.size.height)
        }
      }
      .scrollIndicators(.hidden)
      .background {
        RadialGradient(
          colors: [Color(red: 0.075, green: 0.047, blue: 0.028), .black],
          center: .init(x: 0.27, y: 0.30), startRadius: 0, endRadius: viewport.size.height * 0.51
        )
        .ignoresSafeArea()
      }
    }
  }

  private func spread(pageWidth: CGFloat, textures: BookTextures) -> some View {
    BookPageView(recipe: recipe, animatesGlow: false, surface: .paper)
      .frame(width: pageWidth)
      .frame(minHeight: pageWidth / Self.pageAspect)
      .background { paperSurface(textures) }
      .overlay(alignment: .leading) {
        LinearGradient(
          colors: [.black.opacity(0.64), .clear], startPoint: .leading, endPoint: .trailing
        )
        .frame(width: 24)
      }
      .padding(.leading, Self.facingWidth)
      .background(alignment: .leading) {
        facingLeaf(pageWidth: pageWidth, textures: textures)
          .frame(width: Self.facingWidth - 2)
          .padding(.leading, 2)
          .background(alignment: .leading) {
            textures.material(.coverSpine).frame(width: Self.bindingWidth)
          }
      }
      .padding(.trailing, Self.stackWidth)
      .background(alignment: .trailing) {
        GeometryReader { stack in
          textures.material(.foreEdge)
            .frame(width: stack.size.height, height: Self.stackWidth)
            .rotationEffect(.degrees(90))
            .position(x: Self.stackWidth / 2, y: stack.size.height / 2)
        }
        .frame(width: Self.stackWidth)
      }
      .padding(.trailing, Self.boardWidth)
      .background(alignment: .trailing) {
        textures.material(.coverFront)
          .background(Color(red: 0.21, green: 0.06, blue: 0.04))
          .clipShape(.rect(cornerRadius: 2))
          .frame(width: Self.boardWidth)
          .padding(.vertical, -2)
      }
      .overlay(alignment: .topLeading) {
        textures.material(.ribbon)
          .frame(width: Self.ribbonWidth, height: Self.ribbonHeight)
          .rotationEffect(.degrees(-5), anchor: .top)
          .offset(x: Self.facingWidth - 13, y: -12)
      }
      .overlay {
        RadialGradient(
          stops: [
            .init(color: .clear, location: 0.15),
            .init(color: .black.opacity(0.08), location: 0.55),
            .init(color: .black.opacity(0.32), location: 1),
          ],
          center: .init(x: 0.27, y: 0.15), startRadius: 0, endRadius: pageWidth * 1.75
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
      }
      .overlay {
        LinearGradient(
          stops: [
            .init(color: .black.opacity(0.68), location: 0),
            .init(color: .clear, location: 0.025),
            .init(color: .clear, location: 0.975),
            .init(color: .black.opacity(0.64), location: 1),
          ],
          startPoint: .leading, endPoint: .trailing
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
      }
  }

  private func paperSurface(_ textures: BookTextures) -> some View {
    textures.material(.pagePaper)
      .background(Color.dsSurface)
      .overlay {
        PrintedPageBorder().stroke(Theme.Colors.accent.color.opacity(0.48), lineWidth: 0.75)
          .padding(12)
      }
      .accessibilityHidden(true)
  }

  private func facingLeaf(pageWidth: CGFloat, textures: BookTextures) -> some View {
    GeometryReader { leaf in
      paperSurface(textures)
        .frame(width: pageWidth, height: leaf.size.height)
        .position(x: leaf.size.width - pageWidth / 2, y: leaf.size.height / 2)
    }
    .clipped()
    .overlay {
      LinearGradient(
        colors: [.black.opacity(0.16), .black.opacity(0.68)],
        startPoint: .leading, endPoint: .trailing
      )
    }
    .accessibilityHidden(true)
  }

}

private struct PrintedPageBorder: Shape {
  func path(in rect: CGRect) -> Path {
    var path = Path()
    path.addRect(rect.insetBy(dx: 0.5, dy: 0.5))
    path.addRect(rect.insetBy(dx: 3.5, dy: 3.5))
    for x in [rect.minX + 9, rect.maxX - 9] {
      for y in [rect.minY + 9, rect.maxY - 9] {
        path.move(to: CGPoint(x: x, y: y - 3))
        path.addLine(to: CGPoint(x: x + 3, y: y))
        path.addLine(to: CGPoint(x: x, y: y + 3))
        path.addLine(to: CGPoint(x: x - 3, y: y))
        path.closeSubpath()
      }
    }
    return path
  }
}
