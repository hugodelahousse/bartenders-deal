import Foundation
import Observation

enum VoiceAuthorization: Equatable {
  case undetermined, granted, denied, restricted
}

@MainActor
protocol RecipeVoicePermissions {
  var microphone: VoiceAuthorization { get }
  var speech: VoiceAuthorization { get }
  func requestMicrophone() async -> VoiceAuthorization
  func requestSpeech() async -> VoiceAuthorization
}

enum RecipeVoiceEvent: Sendable {
  case started
  case partial(String)
  case finished(String)
  case failed
}

typealias RecipeVoiceReceiver = @MainActor @Sendable (RecipeVoiceEvent) -> Void

@MainActor
protocol RecipeVoiceCapture {
  func start(_ receive: @escaping RecipeVoiceReceiver)
  func finish()
  func cancel()
}

@MainActor
protocol RecipeVoicePreference {
  var automaticallyOffersVoice: Bool { get nonmutating set }
}

struct StoredRecipeVoicePreference: RecipeVoicePreference {
  private static let key = "recipeEditor.automaticallyOffersVoice"
  private let defaults: UserDefaults

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
  }

  var automaticallyOffersVoice: Bool {
    get { defaults.object(forKey: Self.key) as? Bool ?? true }
    nonmutating set { defaults.set(newValue, forKey: Self.key) }
  }
}

@MainActor @Observable
final class RecipeVoiceSession {
  enum Phase: Equatable {
    case form, offer, authorizing, preparing, listening, finishing
  }

  private let permissions: any RecipeVoicePermissions
  private let capture: any RecipeVoiceCapture
  private let preference: any RecipeVoicePreference
  private var attempt: UUID?
  private(set) var partial = ""
  private var finishTimeout: Task<Void, Never>?
  let allowsVoice: Bool
  private(set) var phase: Phase
  private(set) var transcript: String?
  private(set) var transcriptRevision: UUID?

  init(
    mode: RecipeDraft.Mode, preference: any RecipeVoicePreference,
    permissions: any RecipeVoicePermissions, capture: any RecipeVoiceCapture,
    transcript: String? = nil, offersAutomatically: Bool = true
  ) {
    allowsVoice = mode == .new
    phase =
      allowsVoice && offersAutomatically && preference.automaticallyOffersVoice
      ? .offer : .form
    self.preference = preference
    self.permissions = permissions
    self.capture = capture
    self.transcript = allowsVoice ? transcript : nil
  }

  func offerAgain() {
    guard allowsVoice, phase == .form else { return }
    preference.automaticallyOffersVoice = true
    phase = .offer
  }

  func start() async {
    guard phase == .offer else { return }
    let id = UUID()
    attempt = id
    phase = .authorizing
    var microphone = permissions.microphone
    if microphone == .undetermined { microphone = await permissions.requestMicrophone() }
    guard attempt == id else { return }
    guard microphone == .granted else { useForm(); return }

    var speech = permissions.speech
    if speech == .undetermined { speech = await permissions.requestSpeech() }
    guard attempt == id else { return }
    guard speech == .granted else { useForm(); return }

    phase = .preparing
    capture.start { [weak self] event in
      guard let self, attempt == id else { return }
      switch event {
      case .started: phase = .listening
      case .partial(let text): partial = text
      case .finished(let text): complete(with: text)
      case .failed: useForm()
      }
    }
  }

  func finish() {
    guard phase == .listening else { return }
    phase = .finishing
    finishTimeout = Task { [weak self] in
      do {
        try await Task.sleep(for: .seconds(3))
      } catch {
        return
      }
      guard let self else { return }
      complete(with: partial)
    }
    capture.finish()
  }

  func useForm() {
    guard phase != .form else { return }
    preference.automaticallyOffersVoice = false
    stop()
  }

  func stop() {
    guard phase != .form else { return }
    attempt = nil
    finishTimeout?.cancel()
    finishTimeout = nil
    partial = ""
    phase = .form
    capture.cancel()
  }

  private func complete(with text: String) {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if text.isEmpty {
      useForm()
    } else {
      transcript = text
      transcriptRevision = UUID()
      stop()
    }
  }
}
