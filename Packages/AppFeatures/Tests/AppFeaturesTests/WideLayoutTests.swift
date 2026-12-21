import CoreGraphics
import RecipeKit
import SwiftUI
import Testing

@testable import AppFeatures

/// Where pages split on iPad and iPhone Duo. Sizes are the ones those devices report.
@Suite struct WideLayoutTests {
  private let book = Crease(
    frame: CGRect(x: 465, y: 0, width: 20, height: 669), isVertical: true)
  private let stand = Crease(
    frame: CGRect(x: 0, y: 465, width: 669, height: 20), isVertical: false)

  @Test func phonesKeepOnePage() {
    #expect(Spread(size: CGSize(width: 402, height: 874), crease: nil) == .single)
    #expect(Spread(size: CGSize(width: 382, height: 644), crease: nil) == .single)
    #expect(
      Spread(size: CGSize(width: 440, height: 956), crease: nil, stacksWhenTall: true) == .single)
  }

  @Test func pagesMeetAtTheCrease() {
    #expect(
      Spread(size: CGSize(width: 867, height: 669), crease: book) == .columns(first: 465, gap: 20))
    #expect(
      Spread(size: CGSize(width: 669, height: 951), crease: stand) == .rows(first: 465, gap: 20))
  }

  @Test func aCreaseNearTheEdgeDoesNotSplit() {
    // The page beside the list on an open iPhone Duo starts at the crease.
    let edge = Crease(frame: CGRect(x: 0, y: 0, width: 10, height: 669), isVertical: true)
    #expect(Spread(size: CGSize(width: 391, height: 669), crease: edge) == .single)
  }

  @Test func columnsOnlyInAWideSpace() {
    #expect(Spread(size: CGSize(width: 1376, height: 950), crease: nil) != .single)
    // Tall and square pages (beside the list on iPad) go across the whole width.
    #expect(Spread(size: CGSize(width: 660, height: 1250), crease: nil) == .single)
    #expect(Spread(size: CGSize(width: 976, height: 900), crease: nil) == .single)
  }

  @Test func aShortSpaceSplitsSooner() {
    // A closed iPhone Duo on its side.
    #expect(Spread(size: CGSize(width: 594, height: 432), crease: nil) != .single)
    #expect(Spread(size: CGSize(width: 594, height: 900), crease: nil) == .single)
  }

  @Test func onlyIPhoneDuoTurns() {
    typealias Turns = OrientationDelegate
    #expect(Turns.orientations(display: CGSize(width: 466, height: 678)) == .allButUpsideDown)
    #expect(Turns.orientations(display: CGSize(width: 951, height: 669)) == .allButUpsideDown)
    #expect(Turns.orientations(display: CGSize(width: 402, height: 874)) == .portrait)
    #expect(Turns.orientations(display: CGSize(width: 375, height: 667)) == .portrait)
  }

  @Test func makeModeStacksWhenTall() {
    #expect(
      Spread(
        size: CGSize(width: 1032, height: 1300), crease: nil, fraction: 0.5, stacksWhenTall: true)
        == .rows(first: 650, gap: 0))
  }

  @Test @MainActor func listAndPageNeedRoom() {
    typealias Layout = ListDetail<EmptyView, EmptyView>
    #expect(Layout.columns(width: 402, isRegular: false, crease: nil) == nil)
    #expect(Layout.columns(width: 669, isRegular: true, crease: stand) == nil)
    #expect(Layout.columns(width: 1376, isRegular: true, crease: nil)?.list == 400)
    #expect(Layout.columns(width: 744, isRegular: true, crease: nil)?.list == 330)
    let duo = Layout.columns(width: 867, isRegular: true, crease: book)
    #expect(duo?.list == 465)
    #expect(duo?.gap == 20)
  }

  @Test @MainActor func openingReplacesThePageInsteadOfPushing() {
    let pane = DetailPane()
    pane.open(Fixtures.recipe("iba.negroni"))
    pane.open(Fixtures.recipe("iba.daiquiri"))
    #expect(pane.path.count == 1)
    #expect(pane.shown == AnyHashable(RecipeID("iba.daiquiri")))
    pane.closePage()
    #expect(pane.path.isEmpty)
  }
}
