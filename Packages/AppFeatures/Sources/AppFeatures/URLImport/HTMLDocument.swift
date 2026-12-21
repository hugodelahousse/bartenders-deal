import Foundation

/// A forgiving HTML reader, just enough to import a recipe from a web page (#205): an element
/// tree (unclosed `<p>`, `<li>` and table cells close themselves, stray closing tags are ignored),
/// entities decoded, the JSON-LD scripts kept, other scripts and styles dropped. It is not a
/// browser parser and doesn't try to be: no foreign content, no adoption agency, no scripting.
struct HTMLDocument: Sendable {
  final class Element: @unchecked Sendable {  // built once by the parser, then read-only
    let name: String
    let attributes: [String: String]
    fileprivate(set) var children: [Node] = []

    init(name: String, attributes: [String: String]) {
      self.name = name
      self.attributes = attributes
    }

    subscript(attribute: String) -> String? { attributes[attribute] }

    /// The words of the class attribute, lowercased.
    var classes: [String] {
      (attributes["class"] ?? "").lowercased().split(separator: " ").map(String.init)
    }

    /// All text inside, scripts and styles excluded, whitespace collapsed.
    var text: String {
      var out = ""
      appendText(to: &out)
      return HTMLDocument.collapse(out)
    }

    fileprivate func appendText(to out: inout String) {
      for child in children {
        switch child {
        case .text(let text): out += text
        case .element(let element):
          guard !HTMLDocument.skipped.contains(element.name) else { continue }
          if element.name == "br" || HTMLDocument.blocks.contains(element.name) { out += " " }
          element.appendText(to: &out)
          if HTMLDocument.blocks.contains(element.name) { out += " " }
        }
      }
    }

    /// This element and every element below it, in document order.
    func descendants(where predicate: (Element) -> Bool) -> [Element] {
      var found: [Element] = []
      func walk(_ element: Element) {
        if predicate(element) { found.append(element) }
        for case .element(let child) in element.children { walk(child) }
      }
      walk(self)
      return found
    }
  }

  enum Node: Sendable {
    case element(Element)
    case text(String)
  }

  let root: Element
  /// The contents of every `<script type="application/ld+json">`, in order.
  let jsonLD: [String]

  init(_ html: String) {
    var parser = Parser(html)
    (root, jsonLD) = parser.parse()
  }

  /// `<title>`, decoded.
  var title: String? {
    root.descendants { $0.name == "title" }.first.map(\.text).flatMap { $0.isEmpty ? nil : $0 }
  }

  /// A `<meta property|name="…" content="…">` value: `meta("og:title")`.
  func meta(_ key: String) -> String? {
    root.descendants {
      $0.name == "meta" && ($0["property"] == key || $0["name"] == key)
    }.first?["content"].map(Self.collapse)
  }

  /// `<link rel="…" href="…">`: `link("amphtml")`.
  func link(_ rel: String) -> String? {
    root.descendants {
      $0.name == "link"
        && ($0["rel"] ?? "").lowercased().split(separator: " ").contains { $0 == rel }
    }.first?["href"]
  }

  // MARK: Text blocks

  /// A line of visible text, as a reader would see it on the page.
  struct Block: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
      case heading, listItem, tableRow, paragraph
    }
    var text: String
    var kind: Kind
  }

  /// The page's visible text as lines: headings, list items, table rows (cells joined), and
  /// paragraphs. Navigation, headers, footers, forms, asides and comment threads are left out:
  /// they're never the recipe.
  func blocks() -> [Block] { Self.blocks(of: root) }

  /// `blocks()` for one element's subtree.
  static func blocks(of top: Element) -> [Block] {
    var blocks: [Block] = []
    var current = ""
    var kind = Block.Kind.paragraph
    func flush() {
      let text = Self.collapse(current)
      if !text.isEmpty { blocks.append(Block(text: text, kind: kind)) }
      current = ""
      kind = .paragraph
    }
    func walk(_ element: Element) {
      for child in element.children {
        switch child {
        case .text(let text): current += text
        case .element(let child):
          if Self.skipped.contains(child.name) || Self.chrome.contains(child.name)
            || Self.isChrome(child)
          {
            continue
          }
          if child.name == "br" {
            flush()
            continue
          }
          if child.name == "td" || child.name == "th" {
            current += " "
            walk(child)
            current += " "
            continue
          }
          guard Self.blocks.contains(child.name) else {
            walk(child)
            continue
          }
          flush()
          walk(child)
          kind =
            switch child.name {
            case "h1", "h2", "h3", "h4", "h5", "h6": .heading
            case "li": .listItem
            case "tr": .tableRow
            default: kind
            }
          flush()
        }
      }
    }
    walk(top)
    flush()
    return blocks
  }

  /// Comment threads, share bars, newsletter sign-ups: classes and ids that are never content.
  /// Whole words, or the prefixes listed (a post's own classes, like Substack's
  /// "newsletter-post", must not match).
  private static func isChrome(_ element: Element) -> Bool {
    let words = element.classes + [(element["id"] ?? "").lowercased()]
    return words.contains { word in
      chromeWords.contains(word) || chromePrefixes.contains { word.hasPrefix($0) }
    }
  }

  private static let chromeWords: Set<String> = [
    "comments", "comment-list", "commentlist", "comment-respond", "share", "sharedaddy",
    "social", "newsletter", "related", "breadcrumb", "breadcrumbs", "sidebar", "subscribe",
    "jp-relatedposts", "comments-area",
  ]
  private static let chromePrefixes = [
    "comments-", "comment-list", "share-", "social-", "sidebar-",
  ]

  // MARK: Element kinds

  static let skipped: Set<String> = [
    "script", "style", "noscript", "template", "svg", "head", "iframe", "button", "select",
    "option", "textarea",
  ]
  static let chrome: Set<String> = ["nav", "header", "footer", "aside", "form", "dialog"]
  static let blocks: Set<String> = [
    "p", "div", "li", "ul", "ol", "h1", "h2", "h3", "h4", "h5", "h6", "tr", "table", "section",
    "article", "main", "blockquote", "dd", "dt", "dl", "figure", "figcaption", "pre", "hr",
    "tbody", "thead",
  ]
  fileprivate static let void: Set<String> = [
    "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track",
    "wbr", "param",
  ]
  fileprivate static let rawText: Set<String> = ["script", "style", "textarea", "title"]

  static func collapse(_ text: String) -> String {
    text.split(whereSeparator: { $0.isWhitespace || $0 == "\u{a0}" }).joined(separator: " ")
  }

  // MARK: Entities

  /// `&amp;`, `&#8217;`, `&#x2F;`, `&frac34;` and the other named entities recipes use.
  static func decodeEntities(_ text: String) -> String {
    guard text.contains("&") else { return text }
    // "&nbsp" with no semicolon, which browsers accept.
    let text = text.replacingOccurrences(
      of: #"&nbsp(?!;)"#, with: " ", options: .regularExpression)
    var out = ""
    out.reserveCapacity(text.count)
    var index = text.startIndex
    while let amp = text[index...].firstIndex(of: "&") {
      out += text[index..<amp]
      let rest = text[text.index(after: amp)...]
      if let semi = rest.prefix(12).firstIndex(of: ";") {
        let entity = rest[..<semi]
        if let decoded = decode(entity) {
          out += decoded
          index = text.index(after: semi)
          continue
        }
      }
      out += "&"
      index = text.index(after: amp)
    }
    out += text[index...]
    return out
  }

  private static func decode(_ entity: Substring) -> String? {
    if entity.hasPrefix("#") {
      let digits = entity.dropFirst()
      let value =
        digits.first == "x" || digits.first == "X"
        ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
      return value.flatMap(Unicode.Scalar.init).map { String(Character($0)) }
    }
    return namedEntities[String(entity)]
  }

  private static let namedEntities: [String: String] = [
    "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "ndash": "–",
    "mdash": "—", "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "hellip": "…",
    "frac12": "½", "frac14": "¼", "frac34": "¾", "frac13": "⅓", "frac23": "⅔", "frasl": "⁄",
    "deg": "°", "times": "×", "middot": "·", "bull": "•", "eacute": "é", "egrave": "è",
    "aacute": "á", "agrave": "à", "iacute": "í", "oacute": "ó", "uacute": "ú", "ntilde": "ñ",
    "ccedil": "ç", "uuml": "ü", "ouml": "ö", "auml": "ä", "copy": "©", "reg": "®",
    "trade": "™", "laquo": "«", "raquo": "»", "shy": "", "zwj": "", "zwnj": "", "thinsp": " ",
    "ensp": " ", "emsp": " ",
  ]
}

// MARK: - Parser

extension HTMLDocument {
  /// Tokenizes and builds the tree in one pass over the UTF-8 bytes.
  fileprivate struct Parser {
    let bytes: [UInt8]
    var i = 0
    var stack: [Element]
    var jsonLD: [String] = []

    init(_ html: String) {
      bytes = Array(html.utf8)
      stack = [Element(name: "#document", attributes: [:])]
    }

    mutating func parse() -> (Element, [String]) {
      var textStart = 0
      while i < bytes.count {
        guard bytes[i] == UInt8(ascii: "<") else {
          i += 1
          continue
        }
        let next = i + 1 < bytes.count ? bytes[i + 1] : 0
        let isTag =
          isLetter(next) || next == UInt8(ascii: "/") || next == UInt8(ascii: "!")
          || next == UInt8(ascii: "?")
        guard isTag else {
          i += 1
          continue
        }
        appendText(from: textStart, to: i)
        if next == UInt8(ascii: "!") || next == UInt8(ascii: "?") {
          skipDeclaration()
        } else if next == UInt8(ascii: "/") {
          readClosingTag()
        } else {
          readOpeningTag()
        }
        textStart = i
      }
      appendText(from: textStart, to: bytes.count)
      return (stack[0], jsonLD)
    }

    private func isLetter(_ byte: UInt8) -> Bool {
      (byte >= 65 && byte <= 90) || (byte >= 97 && byte <= 122)
    }

    private func string(_ start: Int, _ end: Int) -> String {
      String(decoding: bytes[start..<end], as: UTF8.self)
    }

    private mutating func appendText(from start: Int, to end: Int) {
      guard end > start else { return }
      let text = HTMLDocument.decodeEntities(string(start, end))
      stack[stack.count - 1].children.append(.text(text))
    }

    /// `<!-- … -->`, `<!DOCTYPE …>`, `<![CDATA[ … ]]>`, `<?xml …?>`.
    private mutating func skipDeclaration() {
      if starts(with: "<!--") {
        i = find("-->", from: i + 4).map { $0 + 3 } ?? bytes.count
      } else {
        i = find(">", from: i).map { $0 + 1 } ?? bytes.count
      }
    }

    private func starts(with literal: String, at position: Int? = nil) -> Bool {
      let start = position ?? i
      let utf8 = Array(literal.utf8)
      guard start + utf8.count <= bytes.count else { return false }
      for (offset, byte) in utf8.enumerated() where lower(bytes[start + offset]) != byte {
        return false
      }
      return true
    }

    private func lower(_ byte: UInt8) -> UInt8 { byte >= 65 && byte <= 90 ? byte + 32 : byte }

    private func find(_ literal: String, from start: Int) -> Int? {
      let utf8 = Array(literal.utf8)
      guard let first = utf8.first else { return nil }
      var position = start
      while position + utf8.count <= bytes.count {
        if lower(bytes[position]) == first, starts(with: literal, at: position) { return position }
        position += 1
      }
      return nil
    }

    private mutating func readName() -> String {
      let start = i
      while i < bytes.count, !isSpace(bytes[i]), bytes[i] != UInt8(ascii: ">"),
        bytes[i] != UInt8(ascii: "/")
      {
        i += 1
      }
      return string(start, i).lowercased()
    }

    private func isSpace(_ byte: UInt8) -> Bool {
      byte == 32 || byte == 9 || byte == 10 || byte == 13 || byte == 12
    }

    private mutating func readClosingTag() {
      i += 2
      let name = readName()
      i = find(">", from: i).map { $0 + 1 } ?? bytes.count
      // Close up to the matching element, if it's open; ignore a stray closing tag.
      guard let index = stack.lastIndex(where: { $0.name == name }), index > 0 else { return }
      stack.removeSubrange(index...)
    }

    private mutating func readOpeningTag() {
      i += 1
      let name = readName()
      var attributes: [String: String] = [:]
      var selfClosing = false
      while i < bytes.count {
        while i < bytes.count, isSpace(bytes[i]) { i += 1 }
        guard i < bytes.count else { break }
        if bytes[i] == UInt8(ascii: ">") {
          i += 1
          break
        }
        if bytes[i] == UInt8(ascii: "/") {
          selfClosing = true
          i += 1
          continue
        }
        let start = i
        while i < bytes.count, !isSpace(bytes[i]), bytes[i] != UInt8(ascii: "="),
          bytes[i] != UInt8(ascii: ">"), !(bytes[i] == UInt8(ascii: "/") && i > start)
        {
          i += 1
        }
        let key = string(start, i).lowercased()
        if i == start { i += 1 }  // a stray character: skip it
        while i < bytes.count, isSpace(bytes[i]) { i += 1 }
        var value = ""
        if i < bytes.count, bytes[i] == UInt8(ascii: "=") {
          i += 1
          while i < bytes.count, isSpace(bytes[i]) { i += 1 }
          if i < bytes.count, bytes[i] == UInt8(ascii: "\"") || bytes[i] == UInt8(ascii: "'") {
            let quote = bytes[i]
            let valueStart = i + 1
            var end = valueStart
            while end < bytes.count, bytes[end] != quote { end += 1 }
            value = string(valueStart, end)
            i = min(end + 1, bytes.count)
          } else {
            let valueStart = i
            while i < bytes.count, !isSpace(bytes[i]), bytes[i] != UInt8(ascii: ">") { i += 1 }
            value = string(valueStart, i)
          }
        }
        if !key.isEmpty, attributes[key] == nil {
          attributes[key] = HTMLDocument.decodeEntities(value)
        }
      }

      closeImplied(before: name)
      let element = Element(name: name, attributes: attributes)
      stack[stack.count - 1].children.append(.element(element))
      if HTMLDocument.rawText.contains(name) {
        // Everything up to the closing tag is text, never markup.
        let end = find("</\(name)", from: i) ?? bytes.count
        let content = string(i, end)
        if name == "script" {
          if (attributes["type"] ?? "").lowercased().contains("ld+json") { jsonLD.append(content) }
        } else {
          element.children.append(.text(HTMLDocument.decodeEntities(content)))
        }
        i = find(">", from: end).map { $0 + 1 } ?? bytes.count
        return
      }
      if !selfClosing, !HTMLDocument.void.contains(name) { stack.append(element) }
    }

    /// `<p>` closes an open `<p>`; `<li>` an open `<li>`; cells and rows their siblings.
    private mutating func closeImplied(before name: String) {
      let closes: [String: (closes: Set<String>, stopAt: Set<String>)] = [
        "li": (["li"], ["ul", "ol"]),
        "p": (["p"], ["div", "section", "article", "li", "td", "th", "blockquote"]),
        "tr": (["tr", "td", "th"], ["table", "tbody", "thead"]),
        "td": (["td", "th"], ["tr", "table"]),
        "th": (["td", "th"], ["tr", "table"]),
        "dt": (["dt", "dd"], ["dl"]),
        "dd": (["dt", "dd"], ["dl"]),
        "option": (["option"], ["select"]),
      ]
      let blockStarts: Set<String> = [
        "div", "ul", "ol", "table", "h1", "h2", "h3", "h4", "h5", "h6", "section", "article",
        "blockquote", "pre", "figure", "header", "footer",
      ]
      if blockStarts.contains(name), let last = stack.last, last.name == "p" {
        stack.removeLast()
        return
      }
      guard let rule = closes[name] else { return }
      for index in stack.indices.reversed() where index > 0 {
        let open = stack[index].name
        if rule.stopAt.contains(open) { return }
        if rule.closes.contains(open) {
          stack.removeSubrange(index...)
          return
        }
      }
    }
  }
}
