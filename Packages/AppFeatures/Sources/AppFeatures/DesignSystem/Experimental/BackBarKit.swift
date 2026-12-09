import SwiftUI

// Experimental (#22), take C · Back Bar. Painted counterparts of the Low Light components:
//   TagChip → HangTagChip, SegmentedToggle/ServingsStepper value → BrassFrameLabel,
//   GlassIconButton → GlassKnobButton, RecipeCard → CabinetDoorCard.
// Key light upper left everywhere: the bitmaps carry it, so nothing here may flip or rotate them.

private enum Ink {
  /// Ink on aged paper labels: ≈7.8:1 on the lit tag, ≈5.3:1 on the shaded one (estimated from
  /// the tag bitmap's average colour; keep the shading ≤ -0.12 brightness or it drops below 4.5:1).
  static let paper = Color(rgb: 0x2A1A10)
}

/// Filter chip as a paper hang tag. Selected = in the light; others in shadow (same bitmap).
struct HangTagChip: View {
  let title: String
  let isSelected: Bool
  let action: () -> Void
  @ScaledMetric(relativeTo: .subheadline) private var height: CGFloat = 36

  init(_ title: String, isSelected: Bool = false, action: @escaping () -> Void = {}) {
    self.title = title
    self.isSelected = isSelected
    self.action = action
  }

  var body: some View {
    let tag = ThreeSlice(left: "skeuo-tag-left", middle: "skeuo-tag-mid", right: "skeuo-tag-right")
    let caps = tag.capWidths(height: height)
    Button(action: action) {
      Text(title)
        .font(.system(.subheadline, design: .serif).weight(isSelected ? .semibold : .regular))
        .foregroundStyle(Ink.paper)
        .lineLimit(1)
        .padding(.leading, caps.leading + height * 0.14)
        .padding(.trailing, caps.trailing + height * 0.2)
        .frame(height: height)
        .background { tag.brightness(isSelected ? 0 : -0.12).saturation(isSelected ? 1 : 0.7) }
    }
    .buttonStyle(PaintedPressStyle())
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

/// A value in an apothecary brass label frame: the stepper's count, a segment, the selected tab.
struct BrassFrameLabel: View {
  let title: String
  var isOn = true
  @ScaledMetric(relativeTo: .subheadline) private var height: CGFloat = 40

  init(_ title: String, isOn: Bool = true) {
    self.title = title
    self.isOn = isOn
  }

  var body: some View {
    let frame = ThreeSlice(
      left: "skeuo-frame-left", middle: "skeuo-frame-mid", right: "skeuo-frame-right")
    let caps = frame.capWidths(height: height)
    Text(title)
      .textStyle(.label)
      .monospacedDigit()
      .foregroundStyle(isOn ? Color.accent : Color.textSecondary)
      .lineLimit(1)
      // The caps include the inner brass lip; keep the text off it.
      .padding(.horizontal, height * 0.18)
      .padding(.leading, caps.leading)
      .padding(.trailing, caps.trailing)
      .frame(height: height)
      .background { frame.brightness(isOn ? 0 : -0.3) }
      .shadow(color: .black.opacity(0.55), radius: 3, x: 2, y: 3)
  }
}

/// Round icon button as a cut-glass cabinet knob. `isOn` turns the glyph ember.
struct GlassKnobButton: View {
  let label: String
  let systemImage: String
  var isOn = false
  var action: () -> Void = {}
  @ScaledMetric(relativeTo: .body) private var size: CGFloat = 44

  var body: some View {
    Button(action: action) {
      Image(systemName: systemImage)
        .symbolVariant(isOn ? .fill : .none)
        .font(.system(size: size * 0.36, weight: .semibold))
        .foregroundStyle(isOn ? Color.action : Color.textPrimary)
        .shadow(color: .black.opacity(0.8), radius: 2, y: 1)
        .frame(width: size, height: size)
        .background { Painted.image("skeuo-knob").resizable().scaledToFit() }
    }
    .buttonStyle(PaintedPressStyle())
    .accessibilityLabel(label)
    .accessibilityAddTraits(isOn ? .isSelected : [])
  }
}

/// Recipe card as a glass-fronted cabinet door: the painted frame is 9-sliced, the drink is seen
/// through the glass (composited with `.lighten`, so the art's black becomes the dark pane and
/// the painted bevel streak stays on top of it), and the brass pull is a separate layer so it
/// never stretches. Grows with Dynamic Type like `RecipeCard`.
struct CabinetDoorCard: View {
  let title: String
  var eyebrow: String?
  var meta: String?
  let art: Image
  var minHeight: CGFloat = 300

  /// Frame width in points (130 px at the source size → 66 px @3x).
  static let frame: CGFloat = 22

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.Space.xs) {
      if let eyebrow { Text(eyebrow).textStyle(.eyebrow).foregroundStyle(.accent) }
      Text(title).textStyle(.title).foregroundStyle(.textPrimary).lineLimit(2)
        .minimumScaleFactor(0.8)
      if let meta { Text(meta).textStyle(.meta).foregroundStyle(.textSecondary) }
    }
    .textOnArt()
    .frame(maxWidth: .infinity, minHeight: minHeight - Self.frame * 2, alignment: .bottomLeading)
    .padding(.horizontal, 14)
    .padding(.bottom, 12)
    .background(alignment: .bottom) {
      // Legibility on glass: the pane darkens toward the bottom rail, like the scrim on RecipeCard.
      LinearGradient(colors: [.clear, .black.opacity(0.72)], startPoint: .top, endPoint: .bottom)
        .frame(height: 140)
    }
    .padding(Self.frame)
    .background {
      ZStack {
        NineSlice(
          name: "skeuo-door",
          insets: .init(
            top: Self.frame, leading: Self.frame, bottom: Self.frame, trailing: Self.frame))
        Color.clear
          .overlay { art.resizable().scaledToFill() }
          .clipped()
          .padding(Self.frame)
          .blendMode(.lighten)
      }
      .compositingGroup()
    }
    .overlay(alignment: .trailing) {
      Circle()
        .fill(
          RadialGradient(
            colors: [Color(rgb: 0xF0C98A), Color(rgb: 0xA8823F), Color(rgb: 0x4A3418)],
            center: .init(x: 0.35, y: 0.3), startRadius: 0, endRadius: 6)
        )
        .frame(width: 10, height: 10)
        .shadow(color: .black.opacity(0.6), radius: 1, x: 1, y: 2)
        .padding(.trailing, 6)
        .accessibilityHidden(true)
    }
    .shadow(color: .black.opacity(0.6), radius: 10, x: 5, y: 9)
    .accessibilityElement(children: .combine)
  }
}
