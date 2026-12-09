import LinkPresentation
import OSLog
import RecipeKit
import SwiftUI
import UIKit

extension EnvironmentValues {
  /// Makes share links. `nil` in routes and previews: share buttons fall back to plain text.
  @Entry var sharer: Sharer? = nil
}

/// Turns a recipe or the book into a short link and opens the share sheet with it. The link
/// preview (title + card image) is attached for Messages, and the same card is uploaded as the
/// og:image so other apps show it too. A link made once is reused while the content is unchanged.
@MainActor
@Observable
final class Sharer {
  enum State: Equatable {
    case idle
    /// Uploading the share for this content (`ShareContent.cacheKey`).
    case creating(String)
    case failed(String)
  }

  private(set) var state = State.idle
  /// What to offer as plain text after a failure.
  private(set) var fallback: ShareContent?

  @ObservationIgnored private let client: any ShareClient
  @ObservationIgnored private let defaults: UserDefaults
  private static let cacheKey = "share.links"
  private static let log = Logger(subsystem: "BartendersDeal", category: "Sharing")

  init(client: any ShareClient = LiveShareClient(), defaults: UserDefaults = .standard) {
    self.client = client
    self.defaults = defaults
  }

  func isCreating(_ content: ShareContent) -> Bool { state == .creating(content.cacheKey) }

  /// Makes (or reuses) the link, then presents the share sheet.
  func share(_ content: ShareContent, volumeUnit: VolumeUnit) async {
    guard !isCreatingAnything else { return }
    let key = content.cacheKey
    let card = ShareCardView(subject: content.subject, volumeUnit: volumeUnit)
    let cardImage = card.jpegData()
    if let cached = links[key], let url = URL(string: cached) {
      present(url: url, title: content.title, card: cardImage)
      return
    }
    state = .creating(key)
    do {
      let url = try await client.create(
        payload: content.payload, preview: content.preview, card: cardImage)
      links[key] = url.absoluteString
      state = .idle
      present(url: url, title: content.title, card: cardImage)
    } catch {
      Self.log.error("Creating a share link failed: \(error)")
      fallback = content
      state = .failed("Couldn't create a link. Check your connection, or share the recipe as text.")
    }
  }

  func dismissFailure() {
    state = .idle
    fallback = nil
  }

  /// After a failure: the share sheet with plain text instead of a link.
  func shareFallbackText() {
    guard let fallback else { return }
    dismissFailure()
    present(items: [fallback.plainText])
  }

  var isCreatingAnything: Bool {
    if case .creating = state { true } else { false }
  }

  private var links: [String: String] {
    get { defaults.dictionary(forKey: Self.cacheKey) as? [String: String] ?? [:] }
    set { defaults.set(newValue, forKey: Self.cacheKey) }
  }

  private func present(url: URL, title: String, card: Data?) {
    let metadata = LPLinkMetadata()
    metadata.originalURL = url
    metadata.url = url
    metadata.title = title
    if let card, let image = UIImage(data: card) {
      metadata.imageProvider = NSItemProvider(object: image)
    }
    present(items: [ShareLinkItem(url: url, metadata: metadata)])
  }

  private func present(items: [Any]) {
    guard let presenter = UIApplication.shared.topViewController else { return }
    let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
    controller.popoverPresentationController?.sourceView = presenter.view
    presenter.present(controller, animated: true)
  }
}

/// The link, with its preview attached so Messages and the share sheet header show the card
/// without fetching the page.
private final class ShareLinkItem: NSObject, UIActivityItemSource {
  let url: URL
  nonisolated(unsafe) let metadata: LPLinkMetadata

  init(url: URL, metadata: LPLinkMetadata) {
    self.url = url
    self.metadata = metadata
  }

  func activityViewControllerPlaceholderItem(_ controller: UIActivityViewController) -> Any { url }

  func activityViewController(
    _ controller: UIActivityViewController,
    itemForActivityType activityType: UIActivity.ActivityType?
  ) -> Any? { url }

  func activityViewControllerLinkMetadata(_ controller: UIActivityViewController) -> LPLinkMetadata?
  { metadata }
}

extension UIApplication {
  /// The view controller on top of the key window, to present UIKit sheets from SwiftUI.
  fileprivate var topViewController: UIViewController? {
    let window = connectedScenes.compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows).first(where: \.isKeyWindow)
    var top = window?.rootViewController
    while let presented = top?.presentedViewController { top = presented }
    return top
  }
}

/// A share button for a toolbar: makes the link and shows a spinner meanwhile. Without a sharer
/// (routes, previews) it shares plain text.
struct ShareButton<Label: View>: View {
  let content: () -> ShareContent
  let volumeUnit: VolumeUnit
  @ViewBuilder let label: () -> Label
  @Environment(\.sharer) private var sharer
  @State private var key: String?

  var body: some View {
    if let sharer {
      Button {
        let content = content()
        key = content.cacheKey
        Task { await sharer.share(content, volumeUnit: volumeUnit) }
      } label: {
        if let key, sharer.state == .creating(key) {
          ProgressView()
        } else {
          label()
        }
      }
    } else {
      let content = content()
      ShareLink(item: content.plainText, subject: Text(content.title)) { label() }
    }
  }
}

extension View {
  /// "Couldn't share link", offering plain text instead. Attach once, above every share button.
  func shareFailureAlert(_ sharer: Sharer) -> some View {
    modifier(ShareFailureAlert(sharer: sharer))
  }
}

private struct ShareFailureAlert: ViewModifier {
  let sharer: Sharer

  func body(content: Content) -> some View {
    content.alert(
      "Couldn't Share Link",
      isPresented: Binding(
        get: { if case .failed = sharer.state { true } else { false } },
        set: { if !$0 { sharer.dismissFailure() } })
    ) {
      Button("Share as Text") { sharer.shareFallbackText() }
      Button("Cancel", role: .cancel) { sharer.dismissFailure() }
    } message: {
      if case .failed(let message) = sharer.state { Text(message) }
    }
  }
}
