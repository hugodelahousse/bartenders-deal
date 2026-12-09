import SwiftUI

/// `scripts/shot gallery-skeuo` / `gallery-skeuo-controls`: the Back Bar take (#22) prototyped
/// on device. Exercises what the mockups can't prove: painted bitmaps stretching to arbitrary
/// content, keeping their detail through Dynamic Type, and art composited behind painted glass.
struct SkeuoGallery: View {
  enum Page { case cards, controls }
  var page: Page = .cards
  @State private var mood = "Spirit-forward"
  @State private var servings = 2

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.xxl) {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
          Text("Back Bar").textStyle(.display)
          Text("Experimental · painted surfaces (#22)").textStyle(.meta)
            .foregroundStyle(.textSecondary)
        }

        if page == .cards { cards } else { controls }
      }
      .padding(.horizontal, Theme.Space.gutter)
      .padding(.bottom, Theme.Space.section)
    }
    .background {
      Painted.image("skeuo-backbar").resizable().scaledToFill()
        .brightness(-0.12)
        .overlay {
          LinearGradient(
            colors: [.black.opacity(0.1), .black.opacity(0.55), .black], startPoint: .top,
            endPoint: .bottom)
        }
        .ignoresSafeArea()
    }
  }

  @ViewBuilder private var cards: some View {
    section("Cabinet door · 9-slice frame, art behind glass") {
      CabinetDoorCard(
        title: "Negroni", eyebrow: "Stirred · Unforgettable", meta: "3 ingredients · 3 min",
        art: Painted.image("skeuo-sample-negroni"))
      HStack(alignment: .top, spacing: Theme.Space.cardGap) {
        CabinetDoorCard(
          title: "Daiquiri", eyebrow: "Shaken", art: Painted.image("skeuo-sample-daiquiri"),
          minHeight: 190)
        CabinetDoorCard(
          title: "Negroni", eyebrow: "Stirred", art: Painted.image("skeuo-sample-negroni"),
          minHeight: 190)
      }
    }

    section("Hang tags · caps keep their shape, middle stretches") {
      FlowRow {
        ForEach(["Gin", "Spirit-forward", "Bitter", "After dinner & digestifs"], id: \.self) {
          item in
          HangTagChip(item, isSelected: item == mood) { mood = item }
        }
      }
    }

  }

  @ViewBuilder private var controls: some View {
    section("Stepper and segments · brass label frames, glass knobs") {
      HStack(spacing: Theme.Space.s) {
        GlassKnobButton(label: "Fewer", systemImage: "minus") {
          servings = max(1, servings - 1)
        }
        BrassFrameLabel("\(servings) \(servings == 1 ? "drink" : "drinks")")
        GlassKnobButton(label: "More", systemImage: "plus") { servings += 1 }
        Spacer(minLength: 0)
        BrassFrameLabel("ml")
        BrassFrameLabel("oz", isOn: false)
      }
      HStack(spacing: Theme.Space.m) {
        GlassKnobButton(label: "Back", systemImage: "chevron.left")
        GlassKnobButton(label: "Share", systemImage: "square.and.arrow.up")
        GlassKnobButton(label: "Favorite", systemImage: "heart", isOn: true)
      }
    }

    section("Dynamic Type · default, xxxLarge, AX3") {
      ForEach([DynamicTypeSize.large, .xxxLarge, .accessibility3], id: \.self) { size in
        // At accessibility sizes the pair no longer fits side by side: stack, don't truncate.
        ViewThatFits(in: .horizontal) {
          HStack(spacing: Theme.Space.s) { dynamicTypePair }
          VStack(alignment: .leading, spacing: Theme.Space.s) { dynamicTypePair }
        }
        .dynamicTypeSize(size)
      }
      VStack(alignment: .leading, spacing: Theme.Space.xs) {
        Text("The same tag as a plain 9-slice at AX3: caps stay small, string and eyelet stretch")
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
        Text("Spirit-forward")
          .font(.system(.subheadline, design: .serif).weight(.semibold))
          .foregroundStyle(Color(rgb: 0x2A1A10))
          .padding(.leading, 30).padding(.trailing, 10).padding(.vertical, 8)
          .background {
            NineSlice(
              name: "skeuo-tag", insets: .init(top: 6, leading: 27, bottom: 6, trailing: 5))
          }
          .dynamicTypeSize(.accessibility3)
      }
    }
  }

  @ViewBuilder private var dynamicTypePair: some View {
    HangTagChip("Spirit-forward", isSelected: true)
    BrassFrameLabel("2 drinks")
  }

  private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content)
    -> some View
  {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      Text(title).textStyle(.eyebrow).foregroundStyle(.accent)
      content()
    }
  }
}

/// Wrapping row for chips of any length.
private struct FlowRow: Layout {
  var spacing: CGFloat = 8

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let rows = arrange(subviews, width: proposal.width ?? .infinity)
    return CGSize(
      width: proposal.width ?? rows.map(\.width).max() ?? 0,
      height: rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0)))
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    var y = bounds.minY
    for row in arrange(subviews, width: bounds.width) {
      var x = bounds.minX
      for index in row.indices {
        let size = subviews[index].sizeThatFits(.unspecified)
        subviews[index].place(at: CGPoint(x: x, y: y), proposal: .init(size))
        x += size.width + spacing
      }
      y += row.height + spacing
    }
  }

  private struct Row {
    var indices: [Int] = []
    var width: CGFloat = 0
    var height: CGFloat = 0
  }

  private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
    var rows = [Row()]
    for index in subviews.indices {
      let size = subviews[index].sizeThatFits(.unspecified)
      if !rows[rows.count - 1].indices.isEmpty,
        rows[rows.count - 1].width + spacing + size.width > width
      {
        rows.append(Row())
      }
      var row = rows[rows.count - 1]
      row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
      row.height = max(row.height, size.height)
      row.indices.append(index)
      rows[rows.count - 1] = row
    }
    return rows
  }
}
