import RecipeKit
import SwiftUI

struct BookArtPage: View {
  let recipe: Recipe

  private let ink = Color(red: 0.19, green: 0.11, blue: 0.07)
  private let facingWidth: CGFloat = 24
  private let stackWidth: CGFloat = 10
  private let boardWidth: CGFloat = 7

  var body: some View {
    GeometryReader { viewport in
      let width = min(max(viewport.size.width - facingWidth - stackWidth - boardWidth - 4, 1), 470)
      ScrollView {
        spread(pageWidth: width)
          .padding(.vertical, 22)
          .frame(maxWidth: .infinity, minHeight: viewport.size.height)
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

  private func spread(pageWidth: CGFloat) -> some View {
    BookPageView(recipe: recipe, animatesGlow: false, surface: .paper)
      .frame(width: pageWidth)
      .frame(minHeight: pageWidth / 0.62)
      .background { paperSurface }
      .overlay(alignment: .leading) {
        LinearGradient(
          colors: [.black.opacity(0.64), .clear], startPoint: .leading, endPoint: .trailing
        )
        .frame(width: 24)
      }
      .padding(.leading, facingWidth)
      .background(alignment: .leading) {
        facingLeaf(pageWidth: pageWidth).frame(width: facingWidth)
      }
      .padding(.trailing, stackWidth)
      .background(alignment: .trailing) {
        GeometryReader { stack in
          BookMaterialView(material: .foreEdge)
            .frame(width: stack.size.height, height: stackWidth)
            .rotationEffect(.degrees(90))
            .position(x: stackWidth / 2, y: stack.size.height / 2)
        }
        .frame(width: stackWidth)
        .padding(.vertical, 3)
      }
      .padding(.trailing, boardWidth)
      .background(alignment: .trailing) {
        coverBoard(pageWidth: pageWidth).frame(width: boardWidth)
      }
      .overlay(alignment: .topLeading) {
        BookMaterialView(material: .ribbon)
          .frame(width: 20, height: 100)
          .rotationEffect(.degrees(-5), anchor: .top)
          .offset(x: facingWidth - 13, y: -12)
      }
      .overlay {
        RadialGradient(
          stops: [
            .init(color: .clear, location: 0.15),
            .init(color: .black.opacity(0.08), location: 0.55),
            .init(color: .black.opacity(0.42), location: 1),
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

  private var paperSurface: some View {
    GeometryReader { paper in
      BookMaterialView(material: .pagePaper)
        .frame(width: paper.size.width * 1.30, height: paper.size.height * 1.29)
        .saturation(0.41)
        .brightness(0.12)
        .position(x: paper.size.width / 2, y: paper.size.height / 2)
    }
    .clipped()
    .clipShape(.rect(cornerRadius: 3))
    .overlay { PrintedPageBorder().stroke(ink.opacity(0.65), lineWidth: 0.75).padding(12) }
    .accessibilityHidden(true)
  }

  private func facingLeaf(pageWidth: CGFloat) -> some View {
    GeometryReader { leaf in
      paperSurface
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

  private func coverBoard(pageWidth: CGFloat) -> some View {
    GeometryReader { board in
      BookMaterialView(material: .coverFront)
        .frame(width: pageWidth, height: board.size.height)
        .position(x: -pageWidth * 0.36, y: board.size.height / 2)
    }
    .clipped()
    .background(Color(red: 0.21, green: 0.06, blue: 0.04))
    .clipShape(.rect(cornerRadius: 4))
    .padding(.vertical, -3)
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
