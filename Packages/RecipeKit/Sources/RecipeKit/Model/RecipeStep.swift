public enum RecipeStepSegment: Hashable, Sendable {
  case text(String)
  case ingredient(index: Int, text: String)
}

extension Recipe {
  /// Parses `{index:label}` tags. The index refers to `ingredients`, including garnishes.
  /// The label is free text and need not match the ingredient name.
  /// Invalid tags fall back to readable text without markup, and stray `}` characters are dropped.
  public func stepSegments(_ step: String) -> [RecipeStepSegment] {
    var segments: [RecipeStepSegment] = []
    var text = ""
    var cursor = step.startIndex
    while cursor < step.endIndex {
      let character = step[cursor]
      step.formIndex(after: &cursor)
      if character == "}" { continue }
      guard character == "{" else {
        text.append(character)
        continue
      }

      let remainder = step[cursor...]
      let end = remainder.firstIndex { $0 == "}" || $0 == "{" } ?? step.endIndex
      let closed = end < step.endIndex && step[end] == "}"
      let parts = step[cursor..<end].split(
        separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
      cursor = closed ? step.index(after: end) : end
      guard parts.count == 2 else {
        text += parts.first ?? ""
        continue
      }

      let label = String(parts[1])
      if closed, let index = Int(parts[0]), ingredients.indices.contains(index), !label.isEmpty {
        if !text.isEmpty { segments.append(.text(text)) }
        text = ""
        segments.append(.ingredient(index: index, text: label))
      } else {
        text += label
      }
    }
    if !text.isEmpty { segments.append(.text(text)) }
    return segments
  }

  public var taggedSteps: [[RecipeStepSegment]] {
    steps.map(stepSegments)
  }

  public var plainTextSteps: [String] {
    taggedSteps.map { segments in
      segments.map {
        switch $0 {
        case .text(let text), .ingredient(_, let text): text
        }
      }.joined()
    }
  }
}
