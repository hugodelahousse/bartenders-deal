import SwiftUI

/// The app's trademark disclaimer (#182). Recipes and the ingredient catalog name real products
/// (Campari, Angostura…) to describe what goes in a drink; the art never shows them. The About
/// screen (#183) shows it.
public enum TrademarkNotice {
  public static var title: String {
    String(localized: "Trademarks", comment: "About screen: heading of the trademark notice")
  }

  public static var text: String {
    String(
      localized: """
        Product and brand names are trademarks of their respective owners and are used only to \
        describe ingredients. Last Word is not affiliated with, sponsored or endorsed by any of \
        them, or by the International Bartenders Association, whose published specs the IBA \
        recipes follow.
        """)
  }
}

/// The notice as an About-screen section: a heading and the text, in the current theme.
public struct TrademarkNoticeView: View {
  public init() {}

  public var body: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      Text(TrademarkNotice.title)
        .textStyle(.meta)
        .foregroundStyle(.textSecondary)
      Text(TrademarkNotice.text)
        .textStyle(.meta)
        .foregroundStyle(.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}

#Preview {
  TrademarkNoticeView().padding().lowLightTheme()
}
