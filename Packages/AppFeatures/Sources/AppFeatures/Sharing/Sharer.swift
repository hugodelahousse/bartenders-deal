import LinkPresentation
import OSLog
import RecipeKit
import SwiftUI
import UIKit

extension EnvironmentValues {
  /// Makes share links. `nil` in routes and previews: share buttons fall back to plain text.
  @Entry var sharer: Sharer? = nil
}

/// What the user asked to share. The `ShareContent` is built at share time, with the sender's
/// current display name.
enum ShareRequest: Hashable {
  case recipe(Recipe)
  case book([Recipe])

  func content(sharedBy: String?, volumeUnit: VolumeUnit) -> ShareContent {
    switch self {
    case .recipe(let recipe): .recipe(recipe, sharedBy: sharedBy, volumeUnit: volumeUnit)
    case .book(let recipes): .book(recipes, sharedBy: sharedBy, volumeUnit: volumeUnit)
    }
  }

  /// Identifies the button that asked, for its spinner.
  var key: String {
    switch self {
    case .recipe(let recipe): "recipe:\(recipe.id)"
    case .book: "book"
    }
  }
}

/// Turns a recipe or the book into a short link and opens the share sheet with it. The link
/// preview (title + card image) is attached for Messages; other apps show the one the website draws
/// (web/share-worker). A link made once is reused while the content is unchanged.
///
/// Shares carry the user's display name ("Hugo"), asked for on the first share and editable from
/// About (at the foot of Ingredients). It's only a label: no account, nothing checks it.
@MainActor
@Observable
final class Sharer {
  enum State: Equatable {
    case idle
    /// Asking for the display name; then sharing `pending`, if any (`nil`: just editing it).
    case askingName(pending: ShareRequest?)
    case creating(key: String)
    case failed(String)
  }

  private(set) var state = State.idle
  /// What to offer as plain text after a failure.
  private(set) var fallback: ShareContent?
  /// The name shares are sent with. Set it with `setDisplayName(_:)`.
  private(set) var displayName: String?

  @ObservationIgnored private let client: any ShareClient
  @ObservationIgnored private let defaults: UserDefaults
  @ObservationIgnored private var volumeUnit = VolumeUnit.ml
  private static let linksKey = "share.links"
  static let nameKey = "share.displayName"
  /// Set once the user has seen the name prompt, so "Not Now" isn't asked again on every share.
  private static let askedKey = "share.askedForName"
  private static let log = Logger(subsystem: "BartendersDeal", category: "Sharing")

  init(client: any ShareClient = LiveShareClient(), defaults: UserDefaults = .standard) {
    self.client = client
    self.defaults = defaults
    displayName = SharePayload.displayName(defaults.string(forKey: Self.nameKey))
  }

  func isCreating(_ request: ShareRequest) -> Bool { state == .creating(key: request.key) }

  var isBusy: Bool {
    switch state {
    case .creating, .askingName(pending: .some): true
    case .idle, .failed, .askingName(pending: nil): false
    }
  }

  /// Makes (or reuses) the link, then presents the share sheet. Asks for a display name first if
  /// the user was never asked.
  func share(_ request: ShareRequest, volumeUnit: VolumeUnit) async {
    guard !isBusy else { return }
    self.volumeUnit = volumeUnit
    if displayName == nil, !defaults.bool(forKey: Self.askedKey) {
      state = .askingName(pending: request)
      return
    }
    await upload(request)
  }

  /// The name prompt from the share menu, without sharing anything.
  func editDisplayName() {
    guard !isBusy else { return }
    state = .askingName(pending: nil)
  }

  /// Answers the name prompt (`nil`: "Not Now", keeps the current name), then shares what was
  /// pending.
  func finishAskingName(_ name: String?) async {
    guard case .askingName(let pending) = state else { return }
    defaults.set(true, forKey: Self.askedKey)
    if let name { setDisplayName(name) }
    state = .idle
    if let pending { await upload(pending) }
  }

  /// Re-reads the name (it changed on another device).
  func reloadDisplayName() {
    let stored = SharePayload.displayName(defaults.string(forKey: Self.nameKey))
    if stored != displayName { displayName = stored }
  }

  func setDisplayName(_ name: String?) {
    displayName = SharePayload.displayName(name)
    defaults.set(displayName, forKey: Self.nameKey)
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

  private func upload(_ request: ShareRequest) async {
    let content = request.content(sharedBy: displayName, volumeUnit: volumeUnit)
    let card = ShareCardView(
      subject: content.subject, sharedBy: content.sharedBy, volumeUnit: volumeUnit
    ).jpegData()
    if let cached = links[content.cacheKey], let url = URL(string: cached) {
      present(url: url, title: content.title, card: card)
      return
    }
    state = .creating(key: request.key)
    do {
      let url = try await client.create(payload: content.payload, preview: content.preview)
      links[content.cacheKey] = url.absoluteString
      state = .idle
      present(url: url, title: content.title, card: card)
    } catch {
      Self.log.error("Creating a share link failed: \(error)")
      fallback = content
      state = .failed(
        String(
          localized: "Couldn't create a link. Check your connection, or share the recipe as text."))
    }
  }

  private var links: [String: String] {
    get { defaults.dictionary(forKey: Self.linksKey) as? [String: String] ?? [:] }
    set { defaults.set(newValue, forKey: Self.linksKey) }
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
  let request: () -> ShareRequest
  let volumeUnit: VolumeUnit
  @ViewBuilder let label: () -> Label
  @Environment(\.sharer) private var sharer

  var body: some View {
    if let sharer {
      Button {
        let request = request()
        Task { await sharer.share(request, volumeUnit: volumeUnit) }
      } label: {
        if sharer.isCreating(request()) {
          ProgressView()
        } else {
          label()
        }
      }
    } else {
      let content = request().content(sharedBy: nil, volumeUnit: volumeUnit)
      ShareLink(item: content.plainText, subject: Text(content.title)) { label() }
    }
  }
}

extension View {
  /// The sharer's alerts: the display-name prompt, and "couldn't share link" with a plain-text
  /// fallback. Attach once, above every share button.
  func shareAlerts(_ sharer: Sharer) -> some View {
    modifier(ShareAlerts(sharer: sharer))
  }
}

private struct ShareAlerts: ViewModifier {
  let sharer: Sharer
  @State private var name = ""

  private var isAskingName: Bool {
    if case .askingName = sharer.state { true } else { false }
  }

  private var isSharing: Bool {
    if case .askingName(.some) = sharer.state { true } else { false }
  }

  func body(content: Content) -> some View {
    content
      .alert(
        isSharing
          ? String(localized: "Who's Sharing?") : String(localized: "Your Sharing Name"),
        isPresented: Binding(
          get: { isAskingName },
          // The buttons answer the prompt; dismissal alone must not count as "Not Now".
          set: { _ in })
      ) {
        TextField("Your name", text: $name)
          .textContentType(.givenName)
        Button(
          isSharing
            ? String(localized: "Share", comment: "Button: share with the name just typed")
            : String(localized: "Save", comment: "Button: save the sharing name")
        ) {
          Task { await sharer.finishAskingName(name) }
        }
        .disabled(SharePayload.displayName(name) == nil)
        .keyboardShortcut(.defaultAction)
        .accessibilityIdentifier("share.name.confirm")
        Button(
          isSharing ? String(localized: "Not Now") : String(localized: "Cancel"), role: .cancel
        ) {
          Task { await sharer.finishAskingName(nil) }
        }
      } message: {
        let example = ShareText.bookTitle(
          by: name.isEmpty
            ? String(localized: "Sam", comment: "An example first name, for a shared title") : name)
        Text(
          """
          Friends see it on what you share, like “\(example)”. \
          Change it any time in About, at the foot of Ingredients.
          """)
      }
      .onChange(of: isAskingName) { _, asking in
        if asking { name = sharer.displayName ?? "" }
      }
      .alert(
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
