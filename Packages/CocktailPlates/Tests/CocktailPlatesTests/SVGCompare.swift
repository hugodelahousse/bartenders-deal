import Foundation

/// Compares two SVG documents structurally: same elements in the same order, same attributes and
/// text, numbers within `tolerance` (the JS rounds coordinates to two decimals). Returns the first
/// difference, or nil.
enum SVGCompare {
  final class Element {
    var name: String
    var attrs: [String: String]
    var children: [Element] = []
    var text = ""
    init(_ name: String, _ attrs: [String: String]) {
      self.name = name
      self.attrs = attrs
    }
  }

  private final class Builder: NSObject, XMLParserDelegate {
    var stack: [Element] = [Element("#root", [:])]
    func parser(
      _ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
      qualifiedName: String?,
      attributes: [String: String]
    ) {
      let e = Element(name, attributes)
      stack.last!.children.append(e)
      stack.append(e)
    }
    func parser(
      _ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?
    ) {
      stack.removeLast()
    }
    func parser(_ parser: XMLParser, foundCharacters string: String) { stack.last!.text += string }
  }

  static func parse(_ svg: String) -> Element? {
    let p = XMLParser(data: Data(svg.utf8))
    let b = Builder()
    p.delegate = b
    return p.parse() ? b.stack[0].children.first : nil
  }

  static func diff(_ a: String, _ b: String, tolerance: Double = 0.015) -> String? {
    guard let ea = parse(a) else { return "reference SVG doesn't parse" }
    guard let eb = parse(b) else { return "port SVG doesn't parse" }
    return diff(ea, eb, path: "svg", tolerance: tolerance)
  }

  private static func diff(_ a: Element, _ b: Element, path: String, tolerance: Double) -> String? {
    if a.name != b.name { return "\(path): <\(a.name)> vs <\(b.name)>" }
    var keys = Set(a.attrs.keys).union(b.attrs.keys)
    keys.remove("xmlns")
    for k in keys.sorted() {
      let defaultValue = (a.name == "rect" && (k == "x" || k == "y")) ? "0" : nil
      guard let va = a.attrs[k] ?? defaultValue, let vb = b.attrs[k] ?? defaultValue else {
        return
          "\(path): attribute \(k) only in \(a.attrs[k] == nil ? "port" : "reference") (\(a.attrs[k] ?? b.attrs[k] ?? ""))"
      }
      if let why = compareValues(va, vb, tolerance) { return "\(path)[@\(k)]: \(why)" }
    }
    let ta = a.text.trimmingCharacters(in: .whitespacesAndNewlines)
    let tb = b.text.trimmingCharacters(in: .whitespacesAndNewlines)
    if ta != tb { return "\(path): text \"\(ta)\" vs \"\(tb)\"" }
    for (i, (ca, cb)) in zip(a.children, b.children).enumerated() {
      if let d = diff(ca, cb, path: "\(path)/\(ca.name)[\(i)]", tolerance: tolerance) {
        let count =
          a.children.count == b.children.count
          ? "" : " (\(a.children.count) vs \(b.children.count) children)"
        return d + count
      }
    }
    if a.children.count != b.children.count {
      return "\(path): \(a.children.count) children vs \(b.children.count)"
    }
    return nil
  }

  private static let number = try! NSRegularExpression(
    pattern: "-?(?:\\d+\\.?\\d*|\\.\\d+)(?:[eE][-+]?\\d+)?")

  /// Splits into alternating text and numbers.
  static func tokens(_ s: String) -> [Token] {
    var out: [Token] = []
    var last = s.startIndex
    for m in number.matches(in: s, range: NSRange(s.startIndex..., in: s)) {
      let r = Range(m.range, in: s)!
      let text = s[last..<r.lowerBound].trimmingCharacters(in: .whitespaces)
      if !text.isEmpty { out.append(.text(text)) }
      out.append(.number(Double(s[r])!))
      last = r.upperBound
    }
    let tail = s[last...].trimmingCharacters(in: .whitespaces)
    if !tail.isEmpty { out.append(.text(tail)) }
    return out
  }

  enum Token: Equatable {
    case text(String)
    case number(Double)
  }

  /// "#fff" → "#ffffff".
  private static func expandHex(_ s: String) -> String {
    let c = Array(s.lowercased())
    guard c.count == 4, c[0] == "#" else { return s.lowercased() }
    return "#" + c[1...].map { "\($0)\($0)" }.joined()
  }

  private static func compareValues(_ a: String, _ b: String, _ tol: Double) -> String? {
    if a == b || expandHex(a) == expandHex(b) { return nil }
    let ta = tokens(a.lowercased()), tb = tokens(b.lowercased())
    if ta.count != tb.count {
      return "\(ta.count) tokens vs \(tb.count): \(a.prefix(120)) | \(b.prefix(120))"
    }
    for (i, (x, y)) in zip(ta, tb).enumerated() {
      switch (x, y) {
      case (.number(let p), .number(let q)):
        if abs(p - q) > tol { return "token \(i): \(p) vs \(q)" }
      default:
        if x != y { return "token \(i): \(x) vs \(y)" }
      }
    }
    return nil
  }
}
