import AVFoundation
import OSLog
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
  private let worker = RecipeVoiceAudioWorker()

  func start(_ receive: @escaping RecipeVoiceReceiver) {
    worker.enqueue { $0.start(receive) }
  }

  func finish() {
    worker.enqueue { $0.finish() }
  }

  func cancel() {
    worker.enqueue { $0.cancel() }
  }
}

// The serial queue owns all worker state and runs the speech result handler.
private final class RecipeVoiceAudioWorker: @unchecked Sendable {
  private enum Unavailable: Error { case speech, input }
  private static let queue = DispatchQueue(label: "BartendersDeal.recipeVoice", qos: .userInitiated)
  private static let logger = Logger(subsystem: "BartendersDeal", category: "RecipeVoice")

  private var attempt: UUID?
  private var partials = RecipeVoicePartialBatch()

  private var recognizer: SFSpeechRecognizer?
  private var engine: AVAudioEngine?
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?
  private var interruption: (any NSObjectProtocol)?
  private var audioSessionActive = false
  private var hasTap = false

  func enqueue(_ perform: @escaping @Sendable (RecipeVoiceAudioWorker) -> Void) {
    Self.queue.async { perform(self) }
  }

  func start(_ receive: @escaping RecipeVoiceReceiver) {
    let id = UUID()
    attempt = id
    do {
      try startAudio(id: id, receive: receive)
      Self.deliver(.started, to: receive)
    } catch {
      cancel()
      Self.deliver(.failed, to: receive)
    }
  }

  private func startAudio(id: UUID, receive: @escaping RecipeVoiceReceiver) throws {
    guard let recognizer = SFSpeechRecognizer(), recognizer.isAvailable,
      recognizer.supportsOnDeviceRecognition
    else { throw Unavailable.speech }

    let recognitionQueue = OperationQueue()
    recognitionQueue.maxConcurrentOperationCount = 1
    recognitionQueue.qualityOfService = .userInitiated
    recognitionQueue.underlyingQueue = Self.queue
    recognizer.queue = recognitionQueue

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
    task = recognizer.recognitionTask(with: request) { [weak self] result, error in
      guard let self, attempt == id else { return }
      if let result, result.isFinal {
        attempt = nil
        partials = .init()
        Self.deliver(.finished(result.bestTranscription.formattedString), to: receive)
      } else if error != nil {
        attempt = nil
        partials = .init()
        Self.deliver(.failed, to: receive)
      } else if let result {
        bufferPartial(result.bestTranscription.formattedString, id: id, receive: receive)
      }
    }
    input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.audioTap(request))
    hasTap = true
    try engine.start()

    interruption = NotificationCenter.default.addObserver(
      forName: AVAudioSession.interruptionNotification, object: audioSession, queue: nil
    ) { [weak self] notification in
      guard
        notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
          == AVAudioSession.InterruptionType.began.rawValue
      else { return }
      self?.enqueue {
        guard $0.attempt == id else { return }
        $0.cancel()
        Self.deliver(.failed, to: receive)
      }
    }
  }

  func finish() {
    stopAudio()
    request?.endAudio()
    task?.finish()
  }

  func cancel() {
    attempt = nil
    partials = .init()
    stopAudio()
    request?.endAudio()
    task?.cancel()
    task = nil
    request = nil
    engine = nil
    recognizer = nil
  }

  private func stopAudio() {
    if let interruption {
      NotificationCenter.default.removeObserver(interruption)
      self.interruption = nil
    }
    engine?.stop()
    if hasTap { engine?.inputNode.removeTap(onBus: 0); hasTap = false }
    if audioSessionActive {
      do {
        try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
      } catch {
        Self.logger.error("Could not deactivate recipe voice audio session")
      }
      audioSessionActive = false
    }
  }

  private static func audioTap(
    _ request: SFSpeechAudioBufferRecognitionRequest
  ) -> AVAudioNodeTapBlock {
    { buffer, _ in request.append(buffer) }
  }

  private func bufferPartial(_ text: String, id: UUID, receive: @escaping RecipeVoiceReceiver) {
    guard partials.enqueue(text) else { return }
    Self.queue.asyncAfter(deadline: .now() + .milliseconds(150)) { [weak self] in
      guard let self, attempt == id, let text = partials.drain() else { return }
      Self.deliver(.partial(text), to: receive)
    }
  }

  private static func deliver(_ event: RecipeVoiceEvent, to receive: @escaping RecipeVoiceReceiver)
  {
    DispatchQueue.main.async { receive(event) }
  }
}

struct RecipeVoicePartialBatch {
  private var latest: String?

  mutating func enqueue(_ text: String) -> Bool {
    defer { latest = text }
    return latest == nil
  }

  mutating func drain() -> String? {
    defer { latest = nil }
    return latest
  }
}
