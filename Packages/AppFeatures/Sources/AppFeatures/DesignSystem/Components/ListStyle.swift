import SwiftUI

// The app's long lists (Recipes, Ingredients) are plain `List`s on the page's background: the
// system spaces rows and sections and draws the separators (aligned to the text, midway between
// rows); we only set the gutter and colours.

extension View {
  /// A plain list on the page's background.
  func pageList() -> some View {
    listStyle(.plain)
      .listSectionSpacing(Theme.Space.l)
      .scrollContentBackground(.hidden)
      .background(Color.dsBackground)
  }

  /// An item of a `pageList`: inset by the gutter, a hairline under it.
  func pageListRow() -> some View {
    listRowInsets(.horizontal, Theme.Space.gutter)
      .listRowBackground(Color.clear)
      .listRowSeparatorTint(Color.hairline)
  }

  /// Something on a `pageList` that isn't an item (a header, a search field, chips, a button):
  /// no separator, inset by the gutter unless `gutter` is false.
  func pageListChrome(gutter: Bool = true) -> some View {
    listRowInsets(.horizontal, gutter ? Theme.Space.gutter : 0)
      // The system's row inset is for items; chrome stacks tight under the title.
      .listRowInsets(.vertical, Theme.Space.xs)
      .listRowBackground(Color.clear)
      .listRowSeparator(.hidden)
  }

  /// A section's title, as its header: it pins under the navigation bar while its rows scroll,
  /// until the next section's header pushes it up under the bar's scroll edge.
  func pageListSectionHeader() -> some View {
    padding(.horizontal, Theme.Space.xs)
      .listRowInsets(.horizontal, Theme.Space.gutter)
      .listRowInsets(.vertical, Theme.Space.s)
  }
}
