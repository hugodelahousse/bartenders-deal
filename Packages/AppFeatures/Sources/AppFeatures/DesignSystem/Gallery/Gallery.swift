import SwiftUI

/// Component gallery for direction C · Low Light. Each page is also its own route
/// (`scripts/shot gallery-cards`), so it can be screenshotted and snapshot-tested directly.
public enum GalleryPage: String, CaseIterable, Identifiable, Sendable {
  case tokens, type, controls, cards, browse, detail, detailPaper

  public var id: String { rawValue }

  var title: String {
    switch self {
    case .tokens: "Color & tokens"
    case .type: "Type"
    case .controls: "Controls"
    case .cards: "Cards & artwork"
    case .browse: "Sample: browse"
    case .detail: "Sample: detail"
    case .detailPaper: "Sample: detail, light art"
    }
  }

  var symbol: String {
    switch self {
    case .tokens: "paintpalette"
    case .type: "textformat"
    case .controls: "slider.horizontal.3"
    case .cards: "photo.on.rectangle"
    case .browse: "rectangle.grid.1x2"
    case .detail: "doc.richtext"
    case .detailPaper: "sun.max"
    }
  }

  @MainActor @ViewBuilder var view: some View {
    switch self {
    case .tokens: TokensPage()
    case .type: TypePage()
    case .controls: ControlsPage()
    case .cards: CardsPage()
    case .browse: SampleBrowse()
    case .detail: SampleDetail(art: .init(key: .low, glass: .rocks))
    case .detailPaper: SampleDetail(art: .init(key: .high, glass: .rocks))
    }
  }
}

struct GalleryIndex: View {
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: Theme.Space.xxl) {
          VStack(alignment: .leading, spacing: Theme.Space.s) {
            Text("Low Light").textStyle(.display)
            Text("Design system · direction C").textStyle(.meta).foregroundStyle(.textSecondary)
          }
          VStack(spacing: 0) {
            ForEach(GalleryPage.allCases) { page in
              NavigationLink(value: page) {
                HStack(spacing: Theme.Space.m) {
                  Image(systemName: page.symbol)
                    .foregroundStyle(.accent)
                    .frame(width: 28)
                  Text(page.title).textStyle(.ingredient)
                  Spacer()
                  Image(systemName: "chevron.right").foregroundStyle(.textTertiary)
                }
                .padding(.vertical, Theme.Space.l)
                .overlay(alignment: .bottom) {
                  Rectangle().fill(Color.hairline).frame(height: 0.5)
                }
                .contentShape(Rectangle())
              }
              .buttonStyle(.plain)
            }
          }
        }
        .padding(.horizontal, Theme.Space.textInset)
      }
      .navigationDestination(for: GalleryPage.self) { page in
        page.view
          .navigationTitle(page.title)
          .navigationBarTitleDisplayMode(.inline)
      }
    }
    .lowLightTheme()
  }
}

/// Page scaffold: black scroll view with an NY heading.
struct GalleryScroll<Content: View>: View {
  let title: String
  @ViewBuilder let content: Content

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.xxl) {
        Text(title).textStyle(.display)
        content
      }
      .padding(.horizontal, Theme.Space.gutter)
      .padding(.bottom, Theme.Space.section)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .lowLightTheme()
  }
}

struct GalleryLabel: View {
  let text: String
  init(_ text: String) { self.text = text }

  var body: some View {
    Text(text).textStyle(.eyebrow).foregroundStyle(.textTertiary)
  }
}

// MARK: - Tokens

struct TokensPage: View {
  private let roles: [(String, RGBA, String)] = [
    ("background", Theme.Colors.background, "#000000"),
    ("surface", Theme.Colors.surface, "#0A0806"),
    ("textPrimary", Theme.Colors.textPrimary, "#F5EFE6"),
    ("textSecondary", Theme.Colors.textSecondary, "text 62%"),
    ("textTertiary", Theme.Colors.textTertiary, "text 50%"),
    ("accent · tungsten", Theme.Colors.accent, "#FFB46B"),
    ("action · ember", Theme.Colors.action, "#FF7A1A"),
    ("selection", Theme.Colors.selection, "#F5EFE6"),
    ("destructive · flare", Theme.Colors.destructive, "#FF5A4E"),
  ]

  var body: some View {
    GalleryScroll(title: "Tokens") {
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Color roles · contrast on black")
        LazyVGrid(
          columns: [GridItem(.flexible(), spacing: Theme.Space.s), GridItem(.flexible())],
          spacing: Theme.Space.s
        ) {
          ForEach(roles, id: \.0) { role in
            swatch(name: role.0, color: role.1, hex: role.2)
          }
        }
      }
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Spacing · 4 pt grid")
        HStack(alignment: .bottom, spacing: Theme.Space.s) {
          ForEach(
            [
              Theme.Space.xs, Theme.Space.s, Theme.Space.m, Theme.Space.l, Theme.Space.xl,
              Theme.Space.xxl, Theme.Space.xxxl, Theme.Space.section,
            ], id: \.self
          ) { space in
            VStack(spacing: Theme.Space.xs) {
              Rectangle().fill(Color.accent.opacity(0.7)).frame(width: space, height: space)
              Text("\(Int(space))").textStyle(.caption).foregroundStyle(.textSecondary)
            }
          }
        }
      }
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Radii · glow")
        HStack(spacing: Theme.Space.m) {
          radius(Theme.Radius.surface, "20")
          radius(Theme.Radius.compactCard, "24")
          radius(Theme.Radius.heroCard, "30")
          Capsule().fill(Color.action).frame(width: 70, height: 40)
            .shadow(Theme.Elevation.emberGlow)
            .overlay { Text("glow").textStyle(.caption).foregroundStyle(.onAction) }
        }
      }
    }
  }

  private func swatch(name: String, color: RGBA, hex: String) -> some View {
    let ratio = color.contrast(on: Theme.Colors.background)
    return HStack(spacing: Theme.Space.s) {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .fill(color.color)
        .overlay {
          RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(Color.hairline, lineWidth: 0.5)
        }
        .frame(width: 40, height: 40)
      VStack(alignment: .leading, spacing: 2) {
        Text(name).textStyle(.meta).foregroundStyle(.textPrimary).lineLimit(1)
          .minimumScaleFactor(0.8)
        Text("\(hex) · \(String(format: "%.1f", ratio)):1")
          .textStyle(.caption).foregroundStyle(.textSecondary)
      }
      Spacer(minLength: 0)
    }
  }

  private func radius(_ value: CGFloat, _ label: String) -> some View {
    RoundedRectangle(cornerRadius: value, style: .continuous)
      .fill(Color.dsSurface)
      .strokeBorder(Color.hairline, lineWidth: 1)
      .frame(width: 70, height: 70)
      .overlay { Text(label).textStyle(.caption).foregroundStyle(.textSecondary) }
  }
}

// MARK: - Type

struct TypePage: View {
  var body: some View {
    GalleryScroll(title: "Type") {
      VStack(alignment: .leading, spacing: Theme.Space.l) {
        ForEach(TextStyle.all, id: \.name) { entry in
          VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            Text(sample(entry.name))
              .textStyle(entry.style)
              .foregroundStyle(entry.name == "quantity" ? Color.accent : Color.textPrimary)
              .lineLimit(1)
              .minimumScaleFactor(0.5)
            Text(
              "\(entry.name) · \(entry.style.face == .newYork ? "New York" : "SF Pro") \(Int(entry.style.size))"
            )
            .textStyle(.caption).foregroundStyle(.textTertiary)
          }
        }
      }
    }
  }

  private func sample(_ name: String) -> String {
    switch name {
    case "displayLarge": "Negroni"
    case "display": "Good evening"
    case "title", "title2", "cardTitle": "Last Word"
    case "lede": "Bitter, sweet, a little dangerous."
    case "quantity": "22.5"
    case "ingredient": "Sweet vermouth"
    case "body": "Stir with ice until very cold."
    case "button": "Mix it · 4 steps"
    case "label": "Spirit-forward"
    case "meta": "Stirred · 3 ingredients · 3 min"
    case "unit": "ml"
    case "eyebrow": "Stirred · Rocks"
    default: "Tonight"
    }
  }
}

// MARK: - Controls

struct ControlsPage: View {
  @State private var mood: String? = "Spirit-forward"
  @State private var servings = 2
  @State private var unit = "ml"
  @State private var query = ""
  @State private var filled = "negroni"

  var body: some View {
    GalleryScroll(title: "Controls") {
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Buttons")
        Button {
        } label: {
          Label("Mix it · 4 steps", systemImage: "play")
        }
        .buttonStyle(.primaryAction)
        HStack(spacing: Theme.Space.m) {
          Button("Add to My Bar") {}.buttonStyle(.secondaryAction)
          GlassEffectContainer(spacing: Theme.Space.s) {
            HStack(spacing: Theme.Space.s) {
              GlassIconButton("Back", systemImage: "chevron.left") {}
              GlassIconButton("Share", systemImage: "square.and.arrow.up") {}
              GlassIconButton("Favorite", systemImage: "heart", isOn: true) {}
            }
          }
        }
      }
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Chips")
        ChipBar(
          ["Spirit-forward", "Bright & sour", "Bitter", "After dinner"], selection: $mood
        ) { $0 }
        .padding(.horizontal, -Theme.Space.gutter)
      }
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Stepper · segmented")
        HStack {
          ServingsStepper(count: $servings)
          Spacer()
          SegmentedToggle([("ml", "ml"), ("oz", "oz")], selection: $unit)
        }
      }
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Search")
        SearchField(text: $query)
        SearchField(text: .constant("negroni"))
      }
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Section header · ingredient rows")
        SectionHeader("Tonight", eyebrow: "Spirit-forward", actionTitle: "See all") {}
        VStack(spacing: 0) {
          IngredientRow("Gin", quantity: "30", unit: "ml", note: "London dry")
          IngredientRow("Campari", quantity: "30", unit: "ml", isMissing: true)
          IngredientRow("Orange peel", quantity: "1", unit: nil, showsDivider: false)
        }
      }
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Method steps")
        VStack(spacing: 0) {
          MethodStepRow(number: 1, text: "Stir with ice for 30 seconds.")
          MethodStepRow(
            number: 2, text: "Strain over a large cube and express an orange peel.",
            showsDivider: false)
        }
      }
    }
  }
}

// MARK: - Cards

struct CardsPage: View {
  var body: some View {
    GalleryScroll(title: "Cards") {
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Hero · mid-tone art")
        RecipeCard(
          "Negroni", artwork: .placeholder(.init(key: .mid, glass: .rocks)), size: .hero,
          meta: "Stirred · 3 ingredients · 3 min"
        ) {
          GlassIconButton("Favorite", systemImage: "heart", size: Theme.Size.iconButtonLarge) {}
        }
      }
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Compact · low, mid, high-key art")
        HStack(spacing: Theme.Space.cardGap) {
          RecipeCard(
            "Last Word",
            artwork: .placeholder(
              .init(key: .low, glass: .coupe, liquid: PlaceholderArt.Liquids.lastWord)),
            eyebrow: "Shaken")
          RecipeCard(
            "Espresso Martini",
            artwork: .placeholder(
              .init(key: .high, glass: .coupe, liquid: PlaceholderArt.Liquids.espresso)),
            eyebrow: "Shaken")
        }
      }
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        GalleryLabel("Empty state")
        EmptyState(
          "Nothing on the shelf", systemImage: "wineglass",
          message: "Add the bottles you have and we'll show what you can mix tonight.",
          actionTitle: "Add bottles"
        ) {}
      }
    }
  }
}
