import Foundation

/// How a drink's other names read on its page.
enum AliasText {
  /// "Also called Hemingway Daiquiri or Papa Doble".
  static func line(_ aliases: [String]) -> String {
    String(localized: "Also called \(aliases.formatted(.list(type: .or)))")
  }
}
