import RecipeKit
import SwiftUI

/// What About links to and credits (#183). The pages are the share service's (web/share-worker,
/// `legal.ts`), so they follow `ShareLinks.baseURL` (https://lastwordbar.app).
enum About {
  static let privacyURL = ShareLinks.baseURL.appending(path: "privacy")
  static let supportURL = ShareLinks.baseURL.appending(path: "support")
  static let termsURL = ShareLinks.baseURL.appending(path: "terms")

  /// "1.0.0 (412)" from the app's Info.plist.
  static var appVersion: String {
    let info = Bundle.main.infoDictionary
    let version = info?["CFBundleShortVersionString"] as? String ?? "?"
    let build = info?["CFBundleVersion"] as? String ?? "?"
    return "\(version) (\(build))"
  }

  /// A font bundled with the app (CocktailPlates' `Resources/Fonts`, with its license file).
  struct Font: Identifiable {
    let name: String
    let copyright: String
    var id: String { name }
  }

  static let fonts = [
    Font(name: "Big Shoulders Display", copyright: "© 2019 The Big Shoulders Project Authors"),
    Font(name: "Cormorant Garamond", copyright: "© 2015 The Cormorant Project Authors"),
    Font(name: "IBM Plex Mono", copyright: "© 2017 IBM Corp."),
  ]
  static let fontLicenseURL = URL(string: "https://openfontlicense.org")!
  static let ibaURL = URL(string: "https://iba-world.com/cocktails/all-cocktails/")!
}

/// About Last Word: the version, the name shares are sent with and the iCloud status (#194), the
/// privacy policy, support and terms, where the recipes come from and the fonts' licenses. A sheet
/// from "About Last Word" at the foot of Ingredients, out of the journeys' way.
struct AboutView: View {
  var version = About.appVersion
  @Environment(\.dismiss) private var dismiss
  @Environment(\.sharer) private var sharer
  @Environment(RecipeLibrary.self) private var library: RecipeLibrary?

  var body: some View {
    NavigationStack {
      List {
        Section {
          VStack(spacing: Theme.Space.xs) {
            Text("Last Word")
              .textStyle(.title)
              .foregroundStyle(.textPrimary)
            Text("Version \(version)")
              .textStyle(.meta)
              .monospacedDigit()
              .foregroundStyle(.textSecondary)
              .accessibilityIdentifier("about.version")
          }
          .frame(maxWidth: .infinity)
          .listRowBackground(Color.clear)
          .accessibilityElement(children: .combine)
        }

        if sharer != nil || library?.sync != nil {
          Section {
            if let sharer { SharingNameRow(sharer: sharer) }
            if let sync = library?.sync?.status { syncRow(sync) }
          } header: {
            header("Sharing & iCloud")
          } footer: {
            if sharer != nil {
              Text("Friends see your name on the drinks and favorites you share.")
                .textStyle(.meta)
                .foregroundStyle(.textSecondary)
            }
          }
        }

        Section {
          link("Privacy Policy", systemImage: "hand.raised", to: About.privacyURL)
            .accessibilityIdentifier("about.privacy")
          link("Support", systemImage: "questionmark.bubble", to: About.supportURL)
            .accessibilityIdentifier("about.support")
          link("Terms of Use", systemImage: "doc.text", to: About.termsURL)
        }

        Section {
          Text(
            "Specs for the IBA official cocktails follow the International Bartenders Association's list. Descriptions and methods are written for Last Word."
          )
          .textStyle(.body)
          .foregroundStyle(.textPrimary)
          .listRowBackground(Color.dsSurface)
          link("IBA Official Cocktails", systemImage: "book", to: About.ibaURL)
        } header: {
          header("Recipes")
        }

        Section {
          ForEach(About.fonts) { font in
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
              Text(font.name).textStyle(.label).foregroundStyle(.textPrimary)
              Text("\(font.copyright) · SIL Open Font License 1.1")
                .textStyle(.meta)
                .foregroundStyle(.textSecondary)
            }
            .accessibilityElement(children: .combine)
            .listRowBackground(Color.dsSurface)
          }
          link("SIL Open Font License", systemImage: "text.document", to: About.fontLicenseURL)
        } header: {
          header("Acknowledgements")
        }
      }
      .scrollContentBackground(.hidden)
      .background(Color.dsBackground)
      .navigationTitle("About")
      .navigationBarTitleDisplayMode(.inline)
      .accessibilityIdentifier("about.sheet")
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done", systemImage: "checkmark") { dismiss() }
        }
      }
    }
  }

  private func header(_ title: LocalizedStringKey) -> some View {
    Text(title).textStyle(.eyebrow).foregroundStyle(.textSecondary)
  }

  /// Whether the user's recipes, bars and favorites follow them through iCloud. A status, not an
  /// action.
  private func syncRow(_ sync: CloudSync.Status) -> some View {
    HStack(spacing: Theme.Space.m) {
      Label(sync.title, systemImage: sync.systemImage)
        .textStyle(.label)
        .foregroundStyle(.textPrimary)
      Spacer(minLength: Theme.Space.s)
      if let detail = sync.detail {
        Text(detail).textStyle(.meta).foregroundStyle(.textSecondary)
      }
    }
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("about.sync")
    .listRowBackground(Color.dsSurface)
  }

  /// A row that opens a web page, with the system's "leaves the app" arrow.
  private func link(_ title: LocalizedStringKey, systemImage: String, to url: URL) -> some View {
    Link(destination: url) {
      HStack {
        Label(title, systemImage: systemImage)
          .textStyle(.label)
          .foregroundStyle(.textPrimary)
        Spacer(minLength: Theme.Space.s)
        Image(systemName: "arrow.up.right")
          .font(.footnote.weight(.semibold))
          .foregroundStyle(.textTertiary)
          .accessibilityHidden(true)
      }
    }
    .listRowBackground(Color.dsSurface)
  }
}

/// The name shares are sent with ("Shared by Hugo"), edited in place. Saved on return or when the
/// sheet closes; an empty field clears it.
private struct SharingNameRow: View {
  let sharer: Sharer
  @State private var name = ""
  @FocusState private var isFocused: Bool

  var body: some View {
    HStack(spacing: Theme.Space.m) {
      Label("Sharing name", systemImage: "person.crop.circle")
        .textStyle(.label)
        .foregroundStyle(.textPrimary)
        .layoutPriority(1)
      TextField("Your name", text: $name)
        .textContentType(.givenName)
        .submitLabel(.done)
        .multilineTextAlignment(.trailing)
        .textStyle(.label)
        .foregroundStyle(.textSecondary)
        .focused($isFocused)
        .onSubmit(save)
        .accessibilityLabel("Sharing name")
        .accessibilityIdentifier("about.sharing.name")
    }
    .listRowBackground(Color.dsSurface)
    .onAppear { name = sharer.displayName ?? "" }
    .onChange(of: isFocused) { _, focused in if !focused { save() } }
    .onDisappear(perform: save)
  }

  private func save() {
    guard SharePayload.displayName(name) != sharer.displayName else { return }
    sharer.setDisplayName(name)
  }
}
