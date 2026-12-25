import Foundation
import RecipeKit

/// Share links: `https://<share service>/r/<id>`, also opened as `bartendersdeal://r/<id>`.
enum ShareLinks {
  /// The share service (web/share-worker). Keep it in sync with the associated domains in
  /// project.yml.
  static let baseURL = URL(string: "https://lastwordbar.app")!
  /// Hosts the service answered on before (#195). Links already sent still open and import.
  static let legacyHosts: Set<String> = ["bartenders-deal-share.delaho-h.workers.dev"]
  static let scheme = "bartendersdeal"

  /// Every https host whose `/r/<id>` links are share links.
  static var hosts: Set<String> { legacyHosts.union([baseURL.host()!]) }
  static func url(id: String) -> URL { baseURL.appending(components: "r", id) }

  /// The share ID in a link the app was opened with, or `nil` if it isn't a share link.
  static func shareID(in url: URL) -> String? {
    let parts = url.pathComponents.filter { $0 != "/" }
    let id: String?
    switch url.scheme?.lowercased() {
    case "https" where hosts.contains(url.host()?.lowercased() ?? ""):
      id = parts.count == 2 && parts[0] == "r" ? parts[1] : nil
    case scheme where url.host()?.lowercased() == "r":
      id = parts.count == 1 ? parts[0] : nil
    default:
      id = nil
    }
    guard let id, id.count == 8, id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) })
    else { return nil }
    return id
  }
}

/// Talks to the share service.
protocol ShareClient: Sendable {
  /// Uploads a share and returns its link.
  func create(payload: SharePayload, preview: SharePreviewText) async throws -> URL
  /// Downloads (and validates) the payload behind a share ID.
  func payload(id: String) async throws -> SharePayload
}

enum ShareClientError: LocalizedError {
  case notFound
  case server(Int)

  var errorDescription: String? {
    switch self {
    case .notFound: String(localized: "This link doesn't exist or was removed.")
    case .server(let status):
      String(
        localized: "The share service answered \(status).",
        comment: "Error opening a shared link; the number is an HTTP status code")
    }
  }
}

struct LiveShareClient: ShareClient {
  var baseURL = ShareLinks.baseURL
  var session = URLSession.shared

  private struct Upload: Encodable {
    let payload: SharePayload
    let preview: SharePreviewText
  }

  private struct Created: Decodable {
    let id: String
  }

  func create(payload: SharePayload, preview: SharePreviewText) async throws -> URL {
    var request = URLRequest(url: baseURL.appending(path: "api/shares"))
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.timeoutInterval = 20
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    request.httpBody = try encoder.encode(Upload(payload: payload, preview: preview))
    let (data, response) = try await session.data(for: request)
    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
    guard status == 201 else { throw ShareClientError.server(status) }
    let created = try JSONDecoder().decode(Created.self, from: data)
    return ShareLinks.url(id: created.id)
  }

  func payload(id: String) async throws -> SharePayload {
    var request = URLRequest(url: baseURL.appending(components: "api", "shares", id))
    request.timeoutInterval = 20
    let (data, response) = try await session.data(for: request)
    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
    guard status != 404 else { throw ShareClientError.notFound }
    guard status == 200 else { throw ShareClientError.server(status) }
    return try SharePayload.decode(data)
  }
}

extension ShareError: @retroactive LocalizedError {
  public var errorDescription: String? {
    switch self {
    case .newerVersion:
      String(
        localized: "This was shared from a newer version of Last Word. Update the app to open it.")
    case .unreadable, .invalid, .tooLarge:
      String(localized: "This link doesn't contain a recipe the app can read.")
    }
  }
}
