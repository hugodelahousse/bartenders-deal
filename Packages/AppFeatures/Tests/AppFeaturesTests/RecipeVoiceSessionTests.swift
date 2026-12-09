import Foundation
import Testing

@testable import AppFeatures

@MainActor
@Suite struct RecipeVoiceSessionTests {
  @Test func partialBatchSchedulesOneDeliveryOfTheLatestText() {
    var batch = RecipeVoicePartialBatch()
    let first = batch.enqueue("Stir")
    let second = batch.enqueue("Stir with")
    let third = batch.enqueue("Stir with ice")
    #expect(first)
    #expect(!second)
    #expect(!third)
    let delivered = batch.drain()
    let empty = batch.drain()
    let next = batch.enqueue("Stir with ice and strain")
    #expect(delivered == "Stir with ice")
    #expect(empty == nil)
    #expect(next)
  }

  @Test(arguments: [VoiceAuthorization.granted, .undetermined])
  func grantedOrRequested(_ initial: VoiceAuthorization) async {
    let permissions = Permissions(initial, initial)
    let capture = Capture()
    let session = session(permissions: permissions, capture: capture)

    await session.start()
    #expect(permissions.requests == (initial == .undetermined ? ["microphone", "speech"] : []))
    #expect(capture.starts == 1)
    #expect(session.phase == .listening)

    session.finish()
    #expect(capture.finishes == 1)
    #expect(session.phase == .finishing)
    capture.receive?(.finished(" Stir with ice. "))
    #expect(session.transcript == "Stir with ice.")
    #expect(session.phase == .form)
    #expect(capture.cancels == 1)
  }

  @Test(arguments: [VoiceAuthorization.denied, .restricted])
  func deniedOrRestricted(_ refusal: VoiceAuthorization) async {
    for (microphone, speech) in [(refusal, .undetermined), (.granted, refusal)] {
      let permissions = Permissions(microphone, speech)
      let capture = Capture()
      let preference = Preference()
      let session = session(preference: preference, permissions: permissions, capture: capture)
      await session.start()
      #expect(permissions.requests.isEmpty)
      #expect(capture.starts == 0)
      #expect(session.phase == .form)
      #expect(!preference.automaticallyOffersVoice)
    }
  }

  @Test func microphoneDenialDoesNotRequestSpeech() async {
    let permissions = Permissions(.undetermined, .undetermined)
    permissions.microphoneResponse = .denied
    let preference = Preference()
    let session = session(preference: preference, permissions: permissions)
    await session.start()
    #expect(permissions.requests == ["microphone"])
    #expect(session.phase == .form)
    #expect(!preference.automaticallyOffersVoice)
  }

  @Test func manualChoiceSurvivesReopeningAndOptInChecksCurrentPermission() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let firstEditor = session(preference: StoredRecipeVoicePreference(defaults: defaults))
    #expect(firstEditor.phase == .offer)
    firstEditor.useForm()

    let reopenedDefaults = try #require(UserDefaults(suiteName: suite))
    let storedPreference = StoredRecipeVoicePreference(defaults: reopenedDefaults)
    let permissions = Permissions(.granted, .denied)
    let reopenedEditor = session(preference: storedPreference, permissions: permissions)
    #expect(reopenedEditor.phase == .form)
    reopenedEditor.offerAgain()
    #expect(reopenedEditor.phase == .offer)
    #expect(storedPreference.automaticallyOffersVoice)
    await reopenedEditor.start()
    #expect(reopenedEditor.phase == .form)
    #expect(session(preference: storedPreference).phase == .form)

    permissions.speech = .granted
    reopenedEditor.offerAgain()
    await reopenedEditor.start()
    #expect(reopenedEditor.phase == .listening)
    reopenedEditor.stop()
    #expect(session(preference: storedPreference).phase == .offer)
  }

  @Test func onlyNewOffersOrStartsVoice() async {
    for mode: RecipeDraft.Mode in [.edit, .remix(of: "iba.negroni"), .new] {
      let capture = Capture()
      let preference = Preference()
      let session = session(mode: mode, preference: preference, capture: capture)
      #expect(session.allowsVoice == (mode == .new))
      #expect(session.phase == (mode == .new ? .offer : .form))
      session.offerAgain()
      await session.start()
      #expect(capture.starts == (mode == .new ? 1 : 0))
      session.stop()
      #expect(preference.automaticallyOffersVoice)
    }
  }

  @Test func cancellationIgnoresLateResultsAndKeepsEarlierReference() async {
    let capture = Capture()
    let preference = Preference()
    let session = session(preference: preference, capture: capture, transcript: "Earlier recipe")
    await session.start()
    capture.receive?(.partial("New text"))
    session.useForm()
    capture.receive?(.finished("Late result"))

    #expect(session.phase == .form)
    #expect(session.partial.isEmpty)
    #expect(session.transcript == "Earlier recipe")
    #expect(capture.cancels == 1)
    #expect(!preference.automaticallyOffersVoice)
  }

  @Test func cancellationDuringPermissionDoesNotStartCaptureOrRequestSpeech() async {
    let permissions = Permissions(.undetermined, .undetermined)
    let capture = Capture()
    let session = session(permissions: permissions, capture: capture)
    permissions.onRequestMicrophone = { session.useForm() }
    await session.start()
    #expect(session.phase == .form)
    #expect(permissions.requests == ["microphone"])
    #expect(capture.starts == 0)
  }

  @Test func cancellationDuringAudioSetupIgnoresLateReadiness() async {
    let capture = Capture()
    capture.startsImmediately = false
    let session = session(capture: capture)
    await session.start()
    #expect(session.phase == .preparing)
    session.finish()
    #expect(capture.finishes == 0)

    let first = capture.receive
    session.useForm()
    #expect(capture.cancels == 1)
    session.offerAgain()
    await session.start()
    first?(.started)
    first?(.partial("Abandoned narration"))
    #expect(session.phase == .preparing)
    #expect(session.partial.isEmpty)

    capture.receive?(.started)
    #expect(session.phase == .listening)
    session.stop()
  }

  @Test(arguments: [true, false])
  func unavailableOrFailedCaptureFallsBack(_ failsAtStart: Bool) async {
    let capture = Capture()
    capture.failsAtStart = failsAtStart
    let preference = Preference()
    let session = session(preference: preference, capture: capture)
    await session.start()
    if !failsAtStart {
      #expect(session.phase == .listening)
      capture.receive?(.failed)
    }
    #expect(session.phase == .form)
    #expect(session.transcript == nil)
    #expect(capture.cancels == 1)
    #expect(!preference.automaticallyOffersVoice)
  }

  private func session(
    mode: RecipeDraft.Mode = .new, preference: any RecipeVoicePreference = Preference(),
    permissions: Permissions = Permissions(.granted, .granted), capture: Capture = Capture(),
    transcript: String? = nil
  ) -> RecipeVoiceSession {
    RecipeVoiceSession(
      mode: mode, preference: preference, permissions: permissions, capture: capture,
      transcript: transcript)
  }

  private final class Preference: RecipeVoicePreference {
    var automaticallyOffersVoice = true
  }

  private final class Permissions: RecipeVoicePermissions {
    var microphone: VoiceAuthorization
    var speech: VoiceAuthorization
    var microphoneResponse: VoiceAuthorization = .granted
    var onRequestMicrophone: (() -> Void)?
    var requests: [String] = []

    init(_ microphone: VoiceAuthorization, _ speech: VoiceAuthorization) {
      self.microphone = microphone
      self.speech = speech
    }

    func requestMicrophone() async -> VoiceAuthorization {
      requests.append("microphone")
      onRequestMicrophone?()
      return microphoneResponse
    }

    func requestSpeech() async -> VoiceAuthorization {
      requests.append("speech")
      return .granted
    }
  }

  private final class Capture: RecipeVoiceCapture {
    var starts = 0
    var finishes = 0
    var cancels = 0
    var failsAtStart = false
    var startsImmediately = true
    var receive: RecipeVoiceReceiver?

    func start(_ receive: @escaping RecipeVoiceReceiver) {
      starts += 1
      self.receive = receive
      if failsAtStart {
        receive(.failed)
      } else if startsImmediately {
        receive(.started)
      }
    }

    func finish() { finishes += 1 }
    func cancel() { cancels += 1 }
  }
}
