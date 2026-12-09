import Observation
import SwiftUI

@MainActor @Observable
final class RecipeVoiceParsing {
  private let timeout: Duration
  private var work: Task<Void, Never>?
  @ObservationIgnored private var deadline: Task<Void, Never>?
  @ObservationIgnored private var apply: ((SpokenRecipe) -> Void)?
  var isRunning: Bool { work != nil }

  init(timeout: Duration = .seconds(8)) {
    self.timeout = timeout
  }

  @discardableResult
  func start(
    _ transcript: String, using parser: any RecipeTranscriptParser,
    apply: @escaping (SpokenRecipe) -> Void
  ) -> Task<Void, Never> {
    cancel()
    self.apply = apply
    let cutoff = ContinuousClock.now.advanced(by: timeout)
    let work = Task { [weak self] in
      let recipe = await parser.parse(transcript)
      guard !Task.isCancelled, let self else { return }
      let apply = self.apply
      self.cancel()
      if ContinuousClock.now < cutoff { apply?(recipe) }
    }
    self.work = work
    deadline = Task { [weak self] in
      do {
        try await ContinuousClock().sleep(until: cutoff)
      } catch {
        return
      }
      guard !Task.isCancelled else { return }
      self?.cancel()
    }
    return work
  }

  func editing(_ draft: Binding<RecipeDraft>) -> Binding<RecipeDraft> {
    Binding(
      get: { draft.wrappedValue },
      set: { value, transaction in
        self.cancel()
        draft.transaction(transaction).wrappedValue = value
      })
  }

  func cancel() {
    work?.cancel()
    deadline?.cancel()
    work = nil
    deadline = nil
    apply = nil
  }
}
