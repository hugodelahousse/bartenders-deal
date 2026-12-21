#if hasFeature(Embedded)
extension String {
  /// The standard library's substring search, which Embedded Swift doesn't have.
  func contains(_ other: String) -> Bool {
    let s = Array(utf8), t = Array(other.utf8)
    guard !t.isEmpty else { return true }
    guard s.count >= t.count else { return false }
    for i in 0...(s.count - t.count)
    where s[i] == t[0] && s[i..<(i + t.count)].elementsEqual(t) { return true }
    return false
  }
}
#endif
