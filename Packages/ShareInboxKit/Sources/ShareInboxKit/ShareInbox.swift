import Foundation

/// A web page shared to the app: its address and, from Safari, the page as it was on screen.
public struct SharedPage: Codable, Equatable, Sendable {
  public var url: URL
  /// `nil` when the sharing app only gave a link; the app then fetches the page itself.
  public var html: String?

  /// Pages over this are shared as a link only.
  public static let maxBytes = 4 << 20

  public init(url: URL, html: String? = nil) {
    self.url = url
    self.html = html.flatMap { $0.isEmpty || $0.utf8.count > Self.maxBytes ? nil : $0 }
  }
}

/// Where shared pages wait, on this iPhone, for the app to read them: one file each in the App
/// Group container, deleted once the app has shown the recipe.
public struct ShareInbox: Sendable {
  public struct Item: Equatable, Sendable {
    public var page: SharedPage
    fileprivate var file: URL
  }

  /// Keep in sync with both targets' entitlements in project.yml.
  public static let appGroup = "group.com.hugodelahousse.BartendersDeal"

  /// Opens the app; it looks in the inbox whenever it becomes active.
  public static let appURL = URL(string: "bartendersdeal://shared")!

  private let folder: URL

  public init(folder: URL) { self.folder = folder }

  /// The App Group's inbox; `nil` if the build isn't entitled to it.
  public static var shared: ShareInbox? {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
      .map { ShareInbox(folder: $0.appending(path: "SharedPages", directoryHint: .isDirectory)) }
  }

  public func add(_ page: SharedPage, now: Date = .now) throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    // The time leads the name, so names sort oldest first.
    let stamp = String(format: "%015.0f", now.timeIntervalSince1970 * 1000)
    let file = folder.appending(path: "\(stamp)-\(UUID().uuidString).json")
    try JSONEncoder().encode(page).write(to: file, options: .atomic)
  }

  /// The page shared first. Files that can't be read are deleted.
  public func next() -> Item? {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
    for name in names.sorted() where name.hasSuffix(".json") {
      let file = folder.appending(path: name)
      if let data = try? Data(contentsOf: file),
        let page = try? JSONDecoder().decode(SharedPage.self, from: data)
      {
        return Item(page: page, file: file)
      }
      try? FileManager.default.removeItem(at: file)
    }
    return nil
  }

  public func remove(_ item: Item) { try? FileManager.default.removeItem(at: item.file) }
}
