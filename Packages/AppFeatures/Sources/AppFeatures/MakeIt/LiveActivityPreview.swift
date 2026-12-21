import MakeItKit
import RecipeKit
import SwiftUI

#if DEBUG || AUTOMATION

/// Routes for the Live Activity's layouts. WidgetKit draws the real thing in SpringBoard, which
/// snapshot tests can't capture, so these render MakeItKit's views directly inside a mock Lock
/// Screen card and Dynamic Island at the system's sizes.
struct LiveActivityPreview: View {
  enum Layout { case lockScreen, island }

  let content: MakeItActivityContent
  let layout: Layout

  init(
    _ id: RecipeID, completedSteps: Int, layout: Layout, servings: Int = 1,
    unit: VolumeUnit = .ml
  ) {
    let attributes = MakeItActivityAttributes(
      recipe: Fixtures.recipe(id), servings: servings, volumeUnit: unit)
    content = MakeItActivityContent(attributes, .init(completedSteps: completedSteps))
    self.layout = layout
  }

  var body: some View {
    ZStack {
      wallpaper
      VStack(spacing: Theme.Space.xxl) {
        switch layout {
        case .lockScreen: lockScreen
        case .island: island
        }
      }
      .padding(.horizontal, 16)
      .frame(maxHeight: .infinity, alignment: .top)
    }
  }

  /// A dim warm gradient standing in for a wallpaper, so the card's translucency reads.
  private var wallpaper: some View {
    LinearGradient(
      colors: [Color(rgb: 0x3A2A1C), Color(rgb: 0x120C08), .black], startPoint: .top,
      endPoint: .bottom
    )
    .ignoresSafeArea()
  }

  private var lockScreen: some View {
    VStack(spacing: Theme.Space.s) {
      Text("9:41")
        .font(.system(size: 84, weight: .semibold, design: .rounded))
        .foregroundStyle(.white.opacity(0.85))
        .padding(.top, Theme.Space.section)
        .padding(.bottom, Theme.Space.section)
      label("Lock Screen")
      MakeItLockScreenView(content)
        .frame(maxWidth: .infinity, maxHeight: 160)
        .background(
          RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(Palette.ink.opacity(0.92).color)
        )
    }
  }

  private var island: some View {
    VStack(spacing: Theme.Space.xxl) {
      VStack(spacing: Theme.Space.s) {
        label("Compact")
        HStack(spacing: 0) {
          MakeItIsland.CompactLeading(content)
          Spacer(minLength: 126)  // the camera
          MakeItIsland.CompactTrailing(content)
        }
        .padding(.horizontal, 10)
        .frame(height: 37)
        .background(Capsule().fill(.black))
        .fixedSize()
      }
      VStack(spacing: Theme.Space.s) {
        label("Minimal")
        MakeItIsland.Minimal(content)
          .frame(width: 37, height: 37)
          .background(Circle().fill(.black))
      }
      VStack(spacing: Theme.Space.s) {
        label("Expanded")
        VStack(spacing: 8) {
          HStack(alignment: .top) {
            MakeItIsland.ExpandedLeading(content)
            Spacer(minLength: 8)
            MakeItIsland.ExpandedTrailing(content)
          }
          MakeItIsland.ExpandedBottom(content)
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 18)
        .frame(width: 371)
        .background(RoundedRectangle(cornerRadius: 44, style: .continuous).fill(.black))
      }
    }
    .padding(.top, Theme.Space.xl)
  }

  private func label(_ text: String) -> some View {
    Text(text)
      .textStyle(.eyebrow)
      .foregroundStyle(.textSecondary)
      .frame(maxWidth: .infinity, alignment: .leading)
  }
}

#endif
