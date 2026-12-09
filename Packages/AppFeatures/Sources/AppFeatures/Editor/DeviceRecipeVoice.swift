import AVFoundation
import Speech

struct DeviceRecipeVoicePermissions: RecipeVoicePermissions {
  var microphone: VoiceAuthorization {
    switch AVAudioApplication.shared.recordPermission {
    case .undetermined: .undetermined
    case .granted: .granted
    case .denied: .denied
    @unknown default: .restricted
    }
  }

  var speech: VoiceAuthorization {
    Self.authorization(SFSpeechRecognizer.authorizationStatus())
  }

  func requestMicrophone() async -> VoiceAuthorization {
    await AVAudioApplication.requestRecordPermission() ? .granted : .denied
  }

  func requestSpeech() async -> VoiceAuthorization {
    await withCheckedContinuation { continuation in
      SFSpeechRecognizer.requestAuthorization { @Sendable status in
        continuation.resume(returning: Self.authorization(status))
      }
    }
  }

  private nonisolated static func authorization(
    _ authorization: SFSpeechRecognizerAuthorizationStatus
  ) -> VoiceAuthorization {
    switch authorization {
    case .notDetermined: .undetermined
    case .authorized: .granted
    case .denied: .denied
    case .restricted: .restricted
    @unknown default: .restricted
    }
  }
}

final class DeviceRecipeVoiceCapture: RecipeVoiceCapture {
  private enum Unavailable: Error { case speech, input }

  private var recognizer: SFSpeechRecognizer?
  private var engine: AVAudioEngine?
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?
  private var interruption: Task<Void, Never>?
  private var audioSessionActive = false
  private var hasTap = false

  func start(_ receive: @escaping @MainActor (RecipeVoiceEvent) -> Void) throws {
    guard let recognizer = SFSpeechRecognizer(), recognizer.isAvailable,
      recognizer.supportsOnDeviceRecognition
    else { throw Unavailable.speech }

    let audioSession = AVAudioSession.sharedInstance()
    try audioSession.setCategory(.record, mode: .measurement)
    try audioSession.setActive(true)
    audioSessionActive = true

    let engine = AVAudioEngine()
    let input = engine.inputNode
    let format = input.outputFormat(forBus: 0)
    guard format.sampleRate > 0, format.channelCount > 0 else { throw Unavailable.input }

    let request = SFSpeechAudioBufferRecognitionRequest()
    request.requiresOnDeviceRecognition = true
    request.shouldReportPartialResults = true
    self.recognizer = recognizer
    self.engine = engine
    self.request = request
    task = recognizer.recognitionTask(with: request, resultHandler: Self.resultHandler(receive))
    input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.audioTap(request))
    hasTap = true
    try engine.start()

    interruption = Task {
      for await notification in NotificationCenter.default.notifications(
        named: AVAudioSession.interruptionNotification
      ) {
        if notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
          == AVAudioSession.InterruptionType.began.rawValue
        {
          receive(.failed)
          return
        }
      }
    }
  }

  func finish() {
    stopAudio()
    request?.endAudio()
    task?.finish()
  }

  func cancel() {
    interruption?.cancel()
    interruption = nil
    stopAudio()
    request?.endAudio()
    task?.cancel()
    task = nil
    request = nil
    engine = nil
    recognizer = nil
  }

  private func stopAudio() {
    engine?.stop()
    if hasTap { engine?.inputNode.removeTap(onBus: 0); hasTap = false }
    if audioSessionActive {
      try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
      audioSessionActive = false
    }
  }

  private nonisolated static func audioTap(
    _ request: SFSpeechAudioBufferRecognitionRequest
  ) -> AVAudioNodeTapBlock {
    { buffer, _ in request.append(buffer) }
  }

  private nonisolated static func resultHandler(
    _ receive: @escaping @MainActor (RecipeVoiceEvent) -> Void
  ) -> (SFSpeechRecognitionResult?, (any Error)?) -> Void {
    { result, error in
      let event: RecipeVoiceEvent
      if let result, result.isFinal {
        event = .finished(result.bestTranscription.formattedString)
      } else if error != nil {
        event = .failed
      } else if let result {
        event = .partial(result.bestTranscription.formattedString)
      } else {
        return
      }
      Task { @MainActor in receive(event) }
    }
  }
}
