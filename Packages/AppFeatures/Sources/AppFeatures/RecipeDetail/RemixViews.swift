import RecipeKit
import SwiftUI

/// "Remix of Negroni ›" under a remix's header; opens the parent.
struct RemixLineage: View {
  let parent: Recipe

  var body: some View {
    NavigationLink(value: parent) {
      HStack(spacing: Theme.Space.s) {
        Image(systemName: "arrow.triangle.branch").foregroundStyle(.accent)
        Text("Remix of \(Text(parent.name).foregroundStyle(.textPrimary))")
          .foregroundStyle(.textSecondary)
        Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.textTertiary)
      }
      .textStyle(.label)
      .padding(.vertical, Theme.Space.s)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .padding(.horizontal, Theme.Space.textInset)
    .padding(.top, Theme.Space.l)
    .accessibilityLabel("Remix of \(parent.name)")
  }
}

/// The recipes remixed from this one, each opening its detail.
struct RemixList: View {
  let remixes: [Recipe]

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionHeader(
        String(localized: "Remixes", comment: "Recipe page section: drinks remixed from this one"),
        eyebrow: String(localized: "\(remixes.count) remixes")
      )
      .padding(.bottom, Theme.Space.xs)
      ForEach(Array(remixes.enumerated()), id: \.element.id) { index, remix in
        NavigationLink(value: remix) {
          HStack(spacing: Theme.Space.m) {
            ArtworkView(.recipeCentered(remix))
              .frame(width: 44, height: 56)
              .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
              Text(remix.name).textStyle(.ingredient).foregroundStyle(.textPrimary)
              Text(RecipeDetailText.eyebrow(remix)).textStyle(.meta).foregroundStyle(
                .textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.textTertiary)
          }
          .padding(.vertical, Theme.Space.s)
          .overlay(alignment: .bottom) {
            if index < remixes.count - 1 {
              Rectangle().fill(Color.hairline).frame(height: 0.5)
            }
          }
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
      }
    }
    .padding(.horizontal, Theme.Space.textInset)
    .padding(.top, Theme.Space.section)
  }
}

/// "From Sam" under the header of a recipe imported from someone's share link.
struct SharedByLine: View {
  let name: String

  var body: some View {
    HStack(spacing: Theme.Space.s) {
      Image(systemName: "person.crop.circle").foregroundStyle(.accent)
      Text("From \(Text(name).foregroundStyle(.textPrimary))", comment: "Who shared the recipe")
        .foregroundStyle(.textSecondary)
    }
    .textStyle(.label)
    .padding(.vertical, Theme.Space.s)
    .padding(.horizontal, Theme.Space.textInset)
    .padding(.top, Theme.Space.l)
    .accessibilityElement(children: .combine)
  }
}
