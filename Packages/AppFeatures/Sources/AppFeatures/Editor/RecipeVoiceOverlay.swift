import SwiftUI

struct RecipeVoiceOverlay: View {
  let voice: RecipeVoiceSession
  @AccessibilityFocusState private var headingFocused: Bool

  private var hasStarted: Bool { voice.phase == .listening || voice.phase == .finishing }

  var body: some View {
    ZStack {
      Color.black.opacity(0.64).ignoresSafeArea()
        .accessibilityHidden(true)
      ScrollView {
        VStack(spacing: Theme.Space.l) {
          Image(systemName: hasStarted ? "waveform" : "mic")
            .font(.title)
            .foregroundStyle(.accent)
            .accessibilityHidden(true)
          Text("Read your recipe aloud")
            .font(.title2.weight(.semibold))
            .foregroundStyle(.textPrimary)
            .accessibilityAddTraits(.isHeader)
            .accessibilityFocused($headingFocused)
          Text(description)
            .foregroundStyle(.textSecondary)
          if hasStarted {
            Text(voice.partial)
              .foregroundStyle(.textPrimary)
              .lineLimit(5, reservesSpace: true)
              .frame(maxWidth: .infinity, alignment: .top)
              .accessibilityHidden(voice.partial.isEmpty)
          }
          primaryAction
          Button(hasStarted ? "Cancel recording" : "Type instead", action: voice.useForm)
            .buttonStyle(.secondaryAction)
            .accessibilityIdentifier("editor.voice.type")
        }
        .multilineTextAlignment(.center)
        .padding(Theme.Space.xl)
        .frame(maxWidth: 440)
        .background(Color.dsSurface, in: .rect(cornerRadius: Theme.Radius.surface))
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity)
      }
      .defaultScrollAnchor(.center, for: .alignment)
    }
    .accessibilityAction(.escape, voice.useForm)
    .onAppear { headingFocused = true }
  }

  @ViewBuilder private var primaryAction: some View {
    switch voice.phase {
    case .offer:
      Button("Start listening") { Task { await voice.start() } }
        .buttonStyle(.primaryAction)
        .accessibilityIdentifier("editor.voice.start")
    case .listening:
      Button("Finish listening", action: voice.finish)
        .buttonStyle(.primaryAction)
        .accessibilityIdentifier("editor.voice.finish")
    case .authorizing, .preparing, .finishing:
      ProgressView().accessibilityHidden(true)
    case .form:
      EmptyView()
    }
  }

  private var description: String {
    switch voice.phase {
    case .form, .offer:
      "Say the ingredients and steps. Your words become a temporary reference while you type, not a saved recipe."
    case .authorizing: "Waiting for permission…"
    case .preparing: "Starting microphone…"
    case .listening: "Listening…"
    case .finishing: "Finishing your transcript…"
    }
  }
}
