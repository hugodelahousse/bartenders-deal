import Synchronization

// Matching words in recipes. The app and the website's WebAssembly build (`Packages/PlateWasm`)
// have to read a recipe the same way, and `NSRegularExpression` would bring ICU along (about
// 40 MB), so both use this small matcher. It knows what the patterns here need: literals, `.`,
// classes, groups, alternation, `? * +`, lookahead, \b \s \d ^ $.

private indirect enum Rx: Sendable {
  case one(@Sendable (Unicode.Scalar) -> Bool)
  case sequence([Rx])
  case either([Rx])
  case optional(Rx)
  case star(Rx)
  case ahead(Rx)
  case wordEdge, start, end

  /// Backtracking match at `i`; `then` continues with what follows.
  func match(_ s: [Unicode.Scalar], _ i: Int, _ then: (Int) -> Int?) -> Int? {
    switch self {
    case .one(let test): return i < s.count && test(s[i]) ? then(i + 1) : nil
    case .sequence(let parts): return Self.run(parts[...], s, i, then)
    case .either(let options):
      for o in options { if let r = o.match(s, i, then) { return r } }
      return nil
    case .optional(let r): return r.match(s, i, then) ?? then(i)
    case .star(let r): return r.match(s, i) { $0 > i ? self.match(s, $0, then) : nil } ?? then(i)
    case .ahead(let r): return r.match(s, i) { $0 } == nil ? nil : then(i)
    case .wordEdge:
      let before = i > 0 && isWord(s[i - 1]), after = i < s.count && isWord(s[i])
      return before != after ? then(i) : nil
    case .start: return i == 0 ? then(i) : nil
    case .end: return i == s.count ? then(i) : nil
    }
  }

  /// Adds what a match can start with to `first`; true when it can match nothing at all, so what
  /// follows counts too.
  func collectFirst(_ first: inout FirstScalars) -> Bool {
    switch self {
    case .one(let test):
      first.add(test)
      return false
    case .sequence(let parts):
      for p in parts where !p.collectFirst(&first) { return false }
      return true
    case .either(let options):
      var empty = false
      for o in options where o.collectFirst(&first) { empty = true }
      return empty
    case .optional(let r), .star(let r):
      _ = r.collectFirst(&first)
      return true
    case .ahead, .wordEdge, .start, .end: return true
    }
  }

  private static func run(
    _ parts: ArraySlice<Rx>, _ s: [Unicode.Scalar], _ i: Int, _ then: (Int) -> Int?
  ) -> Int? {
    guard let first = parts.first else { return then(i) }
    return first.match(s, i) { run(parts.dropFirst(), s, $0, then) }
  }
}

private func isWord(_ c: Unicode.Scalar) -> Bool {
  if c.value < 128 {
    return c == "_" || (c >= "0" && c <= "9") || (c >= "a" && c <= "z") || (c >= "A" && c <= "Z")
  }
  if c.properties.isAlphabetic { return true }
  switch c.properties.generalCategory {
  case .nonspacingMark, .spacingMark, .enclosingMark, .decimalNumber, .connectorPunctuation:
    return true
  default: return false
  }
}
private func isSpace(_ c: Unicode.Scalar) -> Bool {
  c == " " || (c.value >= 9 && c.value <= 13) || c.value == 0xA0
}

/// The ASCII characters a match can start with (any other character might). Most patterns aren't
/// in most names, and this rules a place out without trying.
private struct FirstScalars: Sendable {
  private var low: UInt64 = 0, high: UInt64 = 0

  mutating func add(_ test: (Unicode.Scalar) -> Bool) {
    for v in 0..<UInt8(128) where test(Unicode.Scalar(v)) {
      if v < 64 { low |= 1 << UInt64(v) } else { high |= 1 << UInt64(v - 64) }
    }
  }
  func contains(_ c: Unicode.Scalar) -> Bool {
    let v = UInt64(c.value)
    return v < 64 ? low >> v & 1 == 1 : v >= 128 || high >> (v - 64) & 1 == 1
  }
}

/// A parsed pattern. `first` is nil when it can match an empty text.
private struct Program: Sendable {
  let root: Rx
  let first: FirstScalars?

  init(_ p: String) {
    var parser = RxParser(p: Array(p.unicodeScalars)), first = FirstScalars()
    root = parser.alternation()
    self.first = root.collectFirst(&first) ? nil : first
  }
}

private struct RxParser {
  let p: [Unicode.Scalar]
  var i = 0

  mutating func alternation() -> Rx {
    var options = [sequence()]
    while i < p.count, p[i] == "|" {
      i += 1
      options.append(sequence())
    }
    return options.count == 1 ? options[0] : .either(options)
  }

  mutating func sequence() -> Rx {
    var parts: [Rx] = []
    while i < p.count, p[i] != "|", p[i] != ")" {
      var a = atom()
      if i < p.count {
        switch p[i] {
        case "?": a = .optional(a); i += 1
        case "*": a = .star(a); i += 1
        case "+": a = .sequence([a, .star(a)]); i += 1
        default: break
        }
      }
      parts.append(a)
    }
    return .sequence(parts)
  }

  mutating func atom() -> Rx {
    let c = p[i]
    i += 1
    switch c {
    case ".": return .one { $0 != "\n" }
    case "^": return .start
    case "$": return .end
    case "(":
      var ahead = false
      if p[i] == "?" {
        ahead = p[i + 1] == "="
        i += 2
      }
      let r = alternation()
      i += 1  // )
      return ahead ? .ahead(r) : r
    case "[":
      var chars: [Unicode.Scalar] = []
      while p[i] != "]" {
        chars.append(p[i])
        i += 1
      }
      i += 1
      let set = chars
      return .one { set.contains($0) }
    case "\\":
      let e = p[i]
      i += 1
      switch e {
      case "b": return .wordEdge
      case "s": return .one(isSpace)
      case "d": return .one { $0 >= "0" && $0 <= "9" }
      default: return .one { $0 == e }
      }
    default:
      return .one { $0 == c }
    }
  }
}

/// A compiled pattern, cached by source: recipes are mapped often (every list row builds a spec).
struct Pattern: Sendable {
  private let program: Program
  private let fold: Bool
  private static let cache = Mutex<[String: Program]>([:])

  init(_ p: String, caseInsensitive: Bool = false) {
    fold = caseInsensitive
    program = Self.cache.withLock { cache in
      if let hit = cache[p] { return hit }
      let made = Program(p)
      cache[p] = made
      return made
    }
  }

  /// The patterns are written in lower case, so folding the input is enough.
  private func scalars(_ s: String) -> [Unicode.Scalar] {
    Array((fold ? s.lowercased() : s).unicodeScalars)
  }

  private func first(_ s: [Unicode.Scalar], from: Int = 0) -> Range<Int>? {
    for i in from...max(from, s.count) {
      if let first = program.first, i >= s.count || !first.contains(s[i]) { continue }
      if let end = program.root.match(s, i, { $0 }) { return i..<end }
    }
    return nil
  }

  func test(_ s: String) -> Bool { first(scalars(s)) != nil }

  func firstMatch(_ s: String) -> String? {
    let u = scalars(s)
    return first(u).map { string(u[$0]) }
  }

  func replacing(in s: String, with t: String) -> String {
    let u = scalars(s)
    var out = "", i = 0
    while i <= u.count, let r = first(u, from: i) {
      out += string(u[i..<r.lowerBound]) + t
      i = r.upperBound
      if r.isEmpty { break }
    }
    return i < u.count ? out + string(u[i...]) : out
  }
}

private func string(_ s: ArraySlice<Unicode.Scalar>) -> String {
  var o = String.UnicodeScalarView()
  o.append(contentsOf: s)
  return String(o)
}

/// `\bword\b` in `text`.
func containsWord(_ word: String, in text: String) -> Bool {
  let w = Array(word.unicodeScalars), t = Array(text.unicodeScalars)
  guard !w.isEmpty, t.count >= w.count else { return false }
  func edge(_ i: Int) -> Bool {
    (i > 0 && isWord(t[i - 1])) != (i < t.count && isWord(t[i]))
  }
  for i in 0...(t.count - w.count)
  where t[i] == w[0] && edge(i) && edge(i + w.count) && Array(t[i..<(i + w.count)]) == w {
    return true
  }
  return false
}

/// The indices of `{index:label}` tags in a step.
func taggedIndices(_ s: String) -> [Int] {
  var out: [Int] = [], digits: String?
  for c in s.unicodeScalars {
    if c == "{" {
      digits = ""
    } else if c >= "0", c <= "9", digits != nil {
      digits!.unicodeScalars.append(c)
    } else {
      if c == ":", let d = digits, let n = Int(d) { out.append(n) }
      digits = nil
    }
  }
  return out
}

extension String {
  /// Without the white space around it.
  var trimmed: String {
    var u = Substring(self).unicodeScalars
    while let c = u.first, isSpace(c) { u.removeFirst() }
    while let c = u.last, isSpace(c) { u.removeLast() }
    return String(u)
  }
}
