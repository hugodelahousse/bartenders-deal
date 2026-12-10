import RecipeKit
import SwiftUI

/// "Remix of Negroni ›" under a remix's header; opens the parent.
struct RemixLineage: View {
  let parent: Recipe

  var body: some View {
    NavigationLink(value: parent) {
      HStack(spacing: Theme.Space.s) {
        Image(systemName: "arrow.triangle.branch").foregroundStyle(.accent)
        HStack(spacing: 0) {
          Text("Remix of ").foregroundStyle(.textSecondary)
          Text(parent.name).foregroundStyle(.textPrimary)
        }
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
        "Remixes", eyebrow: "\(remixes.count) \(remixes.count == 1 ? "remix" : "remixes")"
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
      HStack(spacing: 0) {
        Text("From ").foregroundStyle(.textSecondary)
        Text(name).foregroundStyle(.textPrimary)
      }
    }
    .textStyle(.label)
    .padding(.vertical, Theme.Space.s)
    .padding(.horizontal, Theme.Space.textInset)
    .padding(.top, Theme.Space.l)
    .accessibilityElement(children: .combine)
  }
}
