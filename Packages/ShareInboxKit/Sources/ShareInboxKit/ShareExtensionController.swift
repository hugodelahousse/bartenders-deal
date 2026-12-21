import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// "Share › Last Word": take the page, put it in the inbox, open the app, which reads it.
///
/// `NSExtensionContext.open` does nothing in a share extension, so the app is opened through the
/// `UIApplication` in the responder chain. Apple doesn't document that; if it ever stops working,
/// the extension says the recipe is ready, and it opens the next time the app does.
open class ShareExtensionController: UIViewController {
  private let model = ShareExtensionModel()

  open override func viewDidLoad() {
    super.viewDidLoad()
    let host = UIHostingController(
      rootView: ShareExtensionView(model: model) { [weak self] in
        self?.extensionContext?.completeRequest(returningItems: nil)
      })
    addChild(host)
    host.view.frame = view.bounds
    host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.addSubview(host.view)
    host.didMove(toParent: self)
    let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? [])
      .flatMap { $0.attachments ?? [] }
    Task {
      guard let page = await Self.page(from: providers), let inbox = ShareInbox.shared,
        (try? inbox.add(page)) != nil
      else {
        model.state = .failed
        return
      }
      if await openApp() {
        extensionContext?.completeRequest(returningItems: nil)
      } else {
        model.state = .saved(host: page.url.host() ?? "")
      }
    }
  }

  private func openApp() async -> Bool {
    var responder: UIResponder? = self
    while let current = responder {
      if let app = current as? UIApplication { return await app.open(ShareInbox.appURL) }
      responder = current.next
    }
    return false
  }

  /// Safari runs SharePage.js and hands over its result; other apps give only a link.
  private static func page(from providers: [NSItemProvider]) async -> SharedPage? {
    for provider in providers
    where provider.hasItemConformingToTypeIdentifier(UTType.propertyList.identifier) {
      if let page = await scriptResult(provider) { return page }
    }
    for provider in providers where provider.canLoadObject(ofClass: URL.self) {
      let url: URL? = await withCheckedContinuation { done in
        _ = provider.loadObject(ofClass: URL.self) { url, _ in done.resume(returning: url) }
      }
      if let url, isWeb(url) { return SharedPage(url: url) }
    }
    return nil
  }

  private static func scriptResult(_ provider: NSItemProvider) async -> SharedPage? {
    await withCheckedContinuation { done in
      provider.loadItem(forTypeIdentifier: UTType.propertyList.identifier) { item, _ in
        let result =
          (item as? [String: Any])?[NSExtensionJavaScriptPreprocessingResultsKey] as? [String: Any]
        let url = (result?["url"] as? String).flatMap(URL.init(string:))
        guard let url, isWeb(url) else { return done.resume(returning: nil) }
        done.resume(returning: SharedPage(url: url, html: result?["html"] as? String))
      }
    }
  }

  private nonisolated static func isWeb(_ url: URL) -> Bool {
    ["http", "https"].contains(url.scheme?.lowercased() ?? "") && url.host() != nil
  }
}

@MainActor @Observable
public final class ShareExtensionModel {
  public enum State: Equatable {
    case saving
    case saved(host: String)
    case failed
  }
  public var state: State
  public init(state: State = .saving) { self.state = state }
}

public struct ShareExtensionView: View {
  let model: ShareExtensionModel
  let done: () -> Void

  public init(model: ShareExtensionModel, done: @escaping () -> Void) {
    self.model = model
    self.done = done
  }

  public var body: some View {
    NavigationStack {
      VStack(spacing: 12) {
        switch model.state {
        case .saving:
          ProgressView()
        case .saved(let host):
          Text("Ready to review").font(.title2.weight(.semibold))
          Text(
            "Open Last Word to check the recipe from \(host.hasPrefix("www.") ? String(host.dropFirst(4)) : host) and save it."
          )
          .foregroundStyle(.secondary)
        case .failed:
          Text("Couldn't read that").font(.title2.weight(.semibold))
          Text("Share a recipe's web page, or copy its text into Describe It in Last Word.")
            .foregroundStyle(.secondary)
        }
      }
      .multilineTextAlignment(.center)
      .padding(32)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .navigationTitle("Last Word")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) { Button("Done", action: done) }
      }
    }
    .preferredColorScheme(.dark)
  }
}
