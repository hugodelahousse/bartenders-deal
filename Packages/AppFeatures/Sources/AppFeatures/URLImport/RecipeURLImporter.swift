import Foundation
import RecipeKit
import ShareInboxKit

/// Imports a recipe from a link (#205): fetches the page on this iPhone, straight from the site
/// (no server of ours in between), reads it (`WebRecipe`: structured data first, then the
/// page's text) and hands back a `ParsedRecipe` to review in the editor, like a menu scan.
///
/// Only the page's text is used. Its images never are: the app draws its own art.
@MainActor
final class RecipeURLImporter {
  /// What came back from a page.
  struct Imported: Sendable {
    var recipe: ParsedRecipe
    /// The page it was read from, after redirects: saved as the recipe's source.
    var url: URL
    var source: WebRecipe.Source?
  }

  enum ImportError: Error, LocalizedError, Equatable {
    case notALink
    /// 401/402/403/429, or a "checking your browser" page.
    case blocked(host: String)
    case unreachable
    case notAPage
    case tooLarge
    case noRecipe(host: String)

    var errorDescription: String? {
      switch self {
      case .notALink: String(localized: "That doesn't look like a link to a web page.")
      case .blocked(let host):
        String(
          localized:
            "\(host) doesn't let apps read its pages. Copy the recipe's text from the page and paste it here instead.",
          comment: "Link import error; the placeholder is the site, e.g. punchdrink.com")
      case .unreachable:
        String(localized: "Couldn't open that page. Check the link and your connection.")
      case .notAPage: String(localized: "That link isn't a web page.")
      case .tooLarge:
        String(
          localized:
            "That page is too big to read. Copy the recipe's text and paste it here instead.")
      case .noRecipe(let host):
        String(
          localized:
            "Couldn't find a recipe on that \(host) page. Copy the ingredients and method from it and paste them here instead.",
          comment: "Link import error; the placeholder is the site, e.g. punchdrink.com")
      }
    }
  }

  typealias Fetch = @Sendable (URLRequest) async throws -> (Data, URLResponse)

  private let parser: RecipeDraftParser
  private let reader: WebRecipeReader
  private let fetch: Fetch
  nonisolated static let maxBytes = 4 << 20

  /// - Parameters:
  ///   - parser: reads a page with no recipe markup or list, when Apple Intelligence can.
  ///   - knownNames: drink names to find in a headline-style title.
  ///   - fetch: the network; tests pass saved pages.
  init(
    parser: RecipeDraftParser, knownNames: [String] = [],
    fetch: @escaping Fetch = RecipeURLImporter.urlSession
  ) {
    self.parser = parser
    reader = WebRecipeReader(assembler: parser.assembler, knownNames: knownNames)
    self.fetch = fetch
  }

  // MARK: Links

  /// The link in pasted text, when the text is only a link ("https://…", "punchdrink.com/…").
  static func link(in text: String) -> URL? {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty, !text.contains(where: \.isWhitespace) else { return nil }
    let candidate = text.contains("://") ? text : "https://" + text
    guard let url = URL(string: candidate), let scheme = url.scheme?.lowercased(),
      scheme == "https" || scheme == "http", let host = url.host(), host.contains("."),
      !host.hasSuffix("."),
      host.split(separator: ".").last.map({ $0.count >= 2 && $0.allSatisfy(\.isLetter) }) == true
    else { return nil }
    return url
  }

  // MARK: Import

  func importRecipe(from url: URL) async throws -> Imported {
    guard let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
      url.host() != nil
    else { throw ImportError.notALink }
    return try await read(try await load(Self.secure(url)))
  }

  /// A page from the share extension: read as Safari showed it, else fetched from its link.
  func importRecipe(from shared: SharedPage) async throws -> Imported {
    guard let html = shared.html else { return try await importRecipe(from: shared.url) }
    return try await read(Page(html: html, url: shared.url))
  }

  private func read(_ page: Page) async throws -> Imported {
    var document = HTMLDocument(page.html)
    var finalURL = Self.untracked(page.url)
    var web = WebRecipe.read(document)
    // An AMP version sometimes carries the recipe card the main page loads with scripts.
    if web == nil,
      let amp = document.link("amphtml").flatMap({ URL(string: $0, relativeTo: page.url) }),
      let ampPage = try? await load(amp.absoluteURL)
    {
      let ampDocument = HTMLDocument(ampPage.html)
      if let found = WebRecipe.read(ampDocument) {
        web = found
        document = ampDocument
      }
    }
    try Task.checkCancellation()
    if let web {
      return Imported(recipe: reader.parsed(web), url: finalURL, source: web.source)
    }
    // No markup and no list we can see: the model may still read the article's text.
    let host = Self.displayHost(finalURL)
    guard parser.usesModel, parser.availability == .available else {
      throw ImportError.noRecipe(host: host)
    }
    let text = Self.mainText(document)
    guard !text.isEmpty, let parsed = try? await parser.parse(text) else {
      throw ImportError.noRecipe(host: host)
    }
    if let canonical = document.link("canonical").flatMap({ URL(string: $0) }),
      canonical.host() == finalURL.host()
    {
      finalURL = canonical
    }
    return Imported(recipe: parsed, url: finalURL, source: nil)
  }

  /// Reads an already-fetched page: the tests' and routes' way in.
  func read(html: String, url: URL) -> Imported? {
    guard let web = WebRecipe.read(HTMLDocument(html)) else { return nil }
    return Imported(recipe: reader.parsed(web), url: url, source: web.source)
  }

  /// iOS refuses plain http; sites with an old http link nearly all answer on https.
  private static func secure(_ url: URL) -> URL {
    var parts = URLComponents(url: url, resolvingAgainstBaseURL: true)
    if parts?.scheme?.lowercased() == "http" { parts?.scheme = "https" }
    return parts?.url ?? url
  }

  /// The address to credit: without the tracking parameters a shared link picks up.
  static func untracked(_ url: URL) -> URL {
    guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: true),
      let items = parts.queryItems
    else { return url }
    let kept = items.filter { item in
      !item.name.hasPrefix("utm_") && !["fbclid", "gclid", "igshid"].contains(item.name)
    }
    parts.queryItems = kept.isEmpty ? nil : kept
    return parts.url ?? url
  }

  /// "www.punchdrink.com" → "punchdrink.com".
  static func displayHost(_ url: URL) -> String {
    let host = url.host() ?? url.absoluteString
    return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
  }

  /// The article's paragraphs and lists, for the model: capped so it fits its context.
  static func mainText(_ document: HTMLDocument) -> String {
    var text = ""
    for block in document.blocks() where block.text.count >= 3 {
      if text.count + block.text.count > 3500 { break }
      text += block.text + "\n"
    }
    return text
  }

  // MARK: Fetching

  private struct Page {
    var html: String
    var url: URL
  }

  private func load(_ url: URL) async throws -> Page {
    var request = URLRequest(
      url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
    request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
    request.setValue(
      "text/html,application/xhtml+xml;q=0.9,*/*;q=0.5", forHTTPHeaderField: "Accept")
    request.setValue(
      Locale.preferredLanguages.prefix(2).joined(separator: ","),
      forHTTPHeaderField: "Accept-Language")
    let data: Data
    let response: URLResponse
    do {
      (data, response) = try await fetch(request)
    } catch is CancellationError {
      throw CancellationError()
    } catch let error as ImportError {
      throw error
    } catch {
      throw ImportError.unreachable
    }
    let finalURL = response.url ?? url
    let host = Self.displayHost(finalURL)
    let status = (response as? HTTPURLResponse)?.statusCode ?? 200
    if [401, 402, 403, 429, 451].contains(status) { throw ImportError.blocked(host: host) }
    let type = (response.mimeType ?? "text/html").lowercased()
    let html = Self.decode(data, encoding: response.textEncodingName)
    if status == 503, Self.isChallenge(html) { throw ImportError.blocked(host: host) }
    guard (200..<300).contains(status) else { throw ImportError.unreachable }
    guard type.contains("html") || type.contains("xml") || type == "text/plain" else {
      throw ImportError.notAPage
    }
    guard data.count <= Self.maxBytes else { throw ImportError.tooLarge }
    if Self.isChallenge(html) { throw ImportError.blocked(host: host) }
    return Page(html: html, url: finalURL)
  }

  /// Bot checks ("Just a moment…") that need a browser to pass.
  static func isChallenge(_ html: String) -> Bool {
    let head = html.prefix(4000).lowercased()
    return ["<title>just a moment", "<title>attention required", "cf-chl-", "captcha-delivery"]
      .contains { head.contains($0) }
  }

  private static func decode(_ data: Data, encoding name: String?) -> String {
    if let name {
      let cfEncoding = CFStringConvertIANACharSetNameToEncoding(name as CFString)
      if cfEncoding != kCFStringEncodingInvalidId {
        let encoding = String.Encoding(
          rawValue: CFStringConvertEncodingToNSStringEncoding(cfEncoding))
        if let text = String(data: data, encoding: encoding) { return text }
      }
    }
    return String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
  }

  /// A desktop Safari: some sites serve phones a page that loads the recipe with scripts.
  static let userAgent =
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15"

  /// Keeps no cookies or cache, and stops at `maxBytes`.
  static let urlSession: Fetch = { request in
    let (bytes, response) = try await session.bytes(for: request)
    guard response.expectedContentLength <= Int64(maxBytes) else {
      bytes.task.cancel()
      throw ImportError.tooLarge
    }
    var data = Data()
    for try await byte in bytes {
      data.append(byte)
      if data.count > maxBytes {
        bytes.task.cancel()
        throw ImportError.tooLarge
      }
    }
    return (data, response)
  }

  private nonisolated static let session: URLSession = {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForRequest = 10
    configuration.timeoutIntervalForResource = 20
    return URLSession(configuration: configuration)
  }()
}
