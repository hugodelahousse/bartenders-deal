import Foundation

/// Decides whether Browse search text reads like a sentence ("something bitter and stirred with
/// gin") worth sending to the language model, or like keywords ("lime", "negroni", "gin campari")
/// that the plain search handles. Cheap and deterministic: no model call for keywords.
///
/// A sentence is any of:
/// - a question (ends with or contains "?") of at least 2 words;
/// - 5 or more words;
/// - 3 or more words, at least one of them a function word or verb ("with", "and", "something",
///   "isn't", "make"…).
///
/// Callers should still prefer the keyword search when the text names a recipe ("Between the
/// Sheets", "Death in the Afternoon"): see `BrowseModel`.
enum SentenceDetector {
  static func isSentence(_ text: String) -> Bool {
    let words = words(in: text)
    if words.count >= 2 && text.contains("?") { return true }
    if words.count >= 5 { return true }
    return words.count >= 3 && words.contains(where: cues.contains)
  }

  static func words(in text: String) -> [String] {
    text.lowercased()
      .replacingOccurrences(of: "’", with: "'")
      .split { !$0.isLetter && $0 != "'" }
      .map(String.init)
  }

  /// Function words and verbs that rarely appear in a keyword search.
  static let cues: Set<String> = [
    "a", "an", "and", "or", "but", "not", "no", "without", "with", "that", "which", "isn't",
    "aren't", "too", "very", "something", "anything", "some", "me", "i", "i'm", "my", "we",
    "can", "could", "should", "would", "want", "make", "made", "have", "got", "like", "love",
    "for", "less", "more", "what", "whats", "what's", "how", "drink", "cocktail", "is", "it",
    "in", "on", "of", "to",
    // French (#247)
    "un", "une", "et", "ou", "mais", "pas", "sans", "avec", "qui", "que", "trop", "très", "tres",
    "quelque", "chose", "je", "j'ai", "veux", "voudrais", "faire", "comme", "pour", "moins",
    "plus", "au", "aux", "du", "de", "des", "le", "la", "les", "boisson", "est", "peu",
  ]
}
