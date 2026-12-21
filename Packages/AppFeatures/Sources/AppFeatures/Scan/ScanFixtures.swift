import SwiftUI

#if DEBUG || AUTOMATION

/// A made-up shelf for routes and tests: the simulator has no camera, so scan routes feed this
/// shelf's label text (as if Vision had read it) or its drawing (`image()`, for a real Vision run
/// in tests).
@MainActor
enum ScanFixtures {
  /// Each bottle's label, top to bottom.
  static let shelf: [[String]] = [
    ["TANQUERAY", "LONDON DRY GIN"],
    ["CAMPARI", "MILANO"],
    ["MARTINI", "ROSSO", "VERMOUTH"],
    ["Cointreau"],
    ["ANGOSTURA", "AROMATIC BITTERS"],
    ["RITTENHOUSE", "BOTTLED IN BOND"],
    ["HAMILTON", "86", "DEMERARA"],
    ["ESTD 1862", "70cl 40% vol"],
  ]

  /// What the on-device model says about the labels the matcher can't place.
  static let guesses = ["HAMILTON 86 DEMERARA": "Demerara rum"]

  static var matcher: BarScanMatcher { BarScanMatcher(catalog: Fixtures.catalog!) }

  /// `mybar/scan`: the first step, camera shown even on the simulator.
  static func choosing() -> BarScanModel {
    BarScanModel(
      bars: .threeBars(current: 2), matcher: matcher, guesser: nil, isCameraAvailable: true)
  }

  /// `mybar/scan/review`: the shelf read into the Cabin bar (which has rum and orange liqueur).
  static func review() -> BarScanModel {
    BarScanModel(
      bars: .threeBars(current: 2), matcher: matcher, photo: image(), texts: texts,
      guesses: guesses)
  }

  /// `mybar/scan/none`: a photo with nothing the catalog knows.
  static func nothingFound() -> BarScanModel {
    BarScanModel(
      bars: .threeBars(current: 2), matcher: matcher, photo: nil,
      texts: [ScanText("ESTD 1862", CGRect(x: 0.4, y: 0.5, width: 0.2, height: 0.05))])
  }

  /// The shelf as Vision would read it: one line per label row, bottles side by side.
  static var texts: [ScanText] {
    let width = 1 / CGFloat(shelf.count)
    return shelf.enumerated().flatMap { column, lines in
      lines.enumerated().map { row, line in
        ScanText(
          line,
          CGRect(
            x: CGFloat(column) * width + width * 0.15, y: 0.55 - CGFloat(row) * 0.06,
            width: width * 0.7, height: 0.04))
      }
    }
  }

  /// A labelled shelf, about 1600 × 900, in a lit bar.
  static func image() -> UIImage {
    let renderer = ImageRenderer(content: ShelfDrawing(shelf: shelf))
    renderer.scale = 2
    return renderer.uiImage ?? UIImage()
  }
}

private struct ShelfDrawing: View {
  let shelf: [[String]]

  private static let glass: [Color] = [
    Color(red: 0.16, green: 0.36, blue: 0.24), Color(red: 0.62, green: 0.08, blue: 0.1),
    Color(red: 0.36, green: 0.12, blue: 0.1), Color(red: 0.72, green: 0.4, blue: 0.12),
    Color(red: 0.5, green: 0.28, blue: 0.1), Color(red: 0.45, green: 0.24, blue: 0.08),
    Color(red: 0.3, green: 0.16, blue: 0.08), Color(red: 0.2, green: 0.2, blue: 0.24),
  ]

  var body: some View {
    HStack(alignment: .bottom, spacing: 12) {
      ForEach(Array(shelf.enumerated()), id: \.offset) { index, lines in
        bottle(lines, glass: Self.glass[index % Self.glass.count], tall: index.isMultiple(of: 2))
      }
    }
    .padding(.horizontal, 20)
    .padding(.bottom, 30)
    .frame(width: 800, height: 450, alignment: .bottom)
    .background {
      LinearGradient(
        colors: [
          Color(red: 0.12, green: 0.08, blue: 0.05), Color(red: 0.3, green: 0.18, blue: 0.08),
        ],
        startPoint: .top, endPoint: .bottom)
    }
    .overlay(alignment: .bottom) {
      Rectangle().fill(Color(red: 0.24, green: 0.14, blue: 0.07)).frame(height: 30)
    }
  }

  private func bottle(_ lines: [String], glass: Color, tall: Bool) -> some View {
    VStack(spacing: 0) {
      RoundedRectangle(cornerRadius: 3).fill(glass.opacity(0.9)).frame(width: 22, height: 50)
      UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28)
        .fill(glass)
        .frame(width: 86, height: tall ? 300 : 260)
        .overlay {
          VStack(spacing: 3) {
            ForEach(lines, id: \.self) { line in
              Text(line)
                .font(.system(size: line.count > 10 ? 9 : 12, weight: .bold, design: .serif))
                .foregroundStyle(.black)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            }
          }
          .padding(.vertical, 10)
          .padding(.horizontal, 4)
          .frame(width: 80)
          .background(Color(red: 0.96, green: 0.92, blue: 0.83))
        }
    }
  }
}

#endif
