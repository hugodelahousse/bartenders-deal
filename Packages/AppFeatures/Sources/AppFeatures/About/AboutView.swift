import SwiftUI

/// What About links to and credits (#183). The pages are the share service's (web/share-worker,
/// `legal.ts`), so they follow `ShareLinks.baseURL` when the service moves to its own domain.
enum About {
  static let privacyURL = ShareLinks.baseURL.appending(path: "privacy")
  static let supportURL = ShareLinks.baseURL.appending(path: "support")
  static let termsURL = ShareLinks.baseURL.appending(path: "terms")

  /// The trademark notice. Placeholder until #182 settles the wording; keep it one sentence.
  static let trademarkNotice =
    "Brand names belong to their owners; Last Word isn't affiliated with them."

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

/// About Last Word: the version, the privacy policy, support and terms, where the recipes come
/// from, the fonts' licenses, and a word on drinking responsibly. A sheet from "About Last Word" at
/// the foot of Ingredients, out of the journeys' way.
struct AboutView: View {
  var version = About.appVersion
  @Environment(\.dismiss) private var dismiss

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

        Section {
          link("Privacy Policy", systemImage: "hand.raised", to: About.privacyURL)
            .accessibilityIdentifier("about.privacy")
          link("Support", systemImage: "questionmark.bubble", to: About.supportURL)
            .accessibilityIdentifier("about.support")
          link("Terms of Use", systemImage: "doc.text", to: About.termsURL)
        } footer: {
          Text(
            "No accounts, ads or tracking. Your bars and recipes stay on this iPhone and in your iCloud."
          )
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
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
        } footer: {
          VStack(alignment: .leading, spacing: Theme.Space.m) {
            Text(About.trademarkNotice)
              .accessibilityIdentifier("about.trademarks")
            Text("Please drink responsibly.")
          }
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          .padding(.top, Theme.Space.xs)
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

  private func header(_ title: String) -> some View {
    Text(title).textStyle(.eyebrow).foregroundStyle(.textSecondary)
  }

  /// A row that opens a web page, with the system's "leaves the app" arrow.
  private func link(_ title: String, systemImage: String, to url: URL) -> some View {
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
