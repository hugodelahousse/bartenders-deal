import RecipeKit

// A small JSON reader, and the recipe built from it, for the builds without Foundation or Codable.

enum JSON {
  case null
  case bool(Bool)
  case number(Double)
  case string(String)
  case array([JSON])
  case object([(String, JSON)])

  subscript(key: String) -> JSON? {
    guard case .object(let pairs) = self, let hit = pairs.first(where: { $0.0 == key })?.1
    else { return nil }
    if case .null = hit { return nil }
    return hit
  }
  var string: String? { if case .string(let s) = self { s } else { nil } }
  var number: Double? { if case .number(let n) = self { n } else { nil } }
  var bool: Bool? { if case .bool(let b) = self { b } else { nil } }
  var array: [JSON]? { if case .array(let a) = self { a } else { nil } }

  init?(_ bytes: UnsafeBufferPointer<UInt8>) {
    var r = Reader(b: bytes)
    guard let v = r.value() else { return nil }
    self = v
  }

  private struct Reader {
    let b: UnsafeBufferPointer<UInt8>
    var i = 0
    var depth = 0

    private mutating func skip() {
      while i < b.count, b[i] == 32 || (b[i] >= 9 && b[i] <= 13) { i += 1 }
    }
    private mutating func take(_ c: UInt8) -> Bool {
      skip()
      guard i < b.count, b[i] == c else { return false }
      i += 1
      return true
    }
    private mutating func word(_ s: StaticString) -> Bool {
      let n = s.utf8CodeUnitCount
      guard i + n <= b.count else { return false }
      for k in 0..<n where b[i + k] != s.utf8Start[k] { return false }
      i += n
      return true
    }

    mutating func value() -> JSON? {
      skip()
      guard i < b.count, depth < 64 else { return nil }
      depth += 1
      defer { depth -= 1 }
      switch b[i] {
      case UInt8(ascii: "{"):
        i += 1
        var out: [(String, JSON)] = []
        if take(UInt8(ascii: "}")) { return .object(out) }
        repeat {
          skip()
          guard let k = text(), take(UInt8(ascii: ":")), let v = value() else { return nil }
          out.append((k, v))
        } while take(UInt8(ascii: ","))
        return take(UInt8(ascii: "}")) ? .object(out) : nil
      case UInt8(ascii: "["):
        i += 1
        var out: [JSON] = []
        if take(UInt8(ascii: "]")) { return .array(out) }
        repeat {
          guard let v = value() else { return nil }
          out.append(v)
        } while take(UInt8(ascii: ","))
        return take(UInt8(ascii: "]")) ? .array(out) : nil
      case UInt8(ascii: "\""): return text().map(JSON.string)
      case UInt8(ascii: "t"): return word("true") ? .bool(true) : nil
      case UInt8(ascii: "f"): return word("false") ? .bool(false) : nil
      case UInt8(ascii: "n"): return word("null") ? .null : nil
      default: return digits().map(JSON.number)
      }
    }

    private mutating func digits() -> Double? {
      let start = i
      while i < b.count, b[i] != 44, b[i] != 93, b[i] != 125, b[i] > 32 { i += 1 }
      return Double(String(decoding: b[start..<i], as: UTF8.self))
    }

    private mutating func hex4() -> UInt32? {
      guard i + 4 <= b.count else { return nil }
      let v = UInt32(String(decoding: b[i..<(i + 4)], as: UTF8.self), radix: 16)
      i += 4
      return v
    }

    private mutating func text() -> String? {
      guard i < b.count, b[i] == 34 else { return nil }
      i += 1
      var out: [UInt8] = []
      while i < b.count {
        let c = b[i]
        i += 1
        if c == 34 { return String(decoding: out, as: UTF8.self) }
        guard c == 92, i < b.count else {
          out.append(c)
          continue
        }
        let e = b[i]
        i += 1
        switch e {
        case UInt8(ascii: "n"): out.append(10)
        case UInt8(ascii: "t"): out.append(9)
        case UInt8(ascii: "r"): out.append(13)
        case UInt8(ascii: "b"): out.append(8)
        case UInt8(ascii: "f"): out.append(12)
        case UInt8(ascii: "u"):
          guard var v = hex4() else { return nil }
          if v >= 0xD800, v < 0xDC00, i + 6 <= b.count, b[i] == 92, b[i + 1] == 117 {
            i += 2
            guard let low = hex4(), low >= 0xDC00, low < 0xE000 else { return nil }
            v = 0x10000 + (v - 0xD800) << 10 + (low - 0xDC00)
          }
          guard let u = Unicode.Scalar(v) else { return nil }
          out.append(contentsOf: Array(String(Character(u)).utf8))
        default: out.append(e)
        }
      }
      return nil
    }
  }
}

extension Recipe {
  /// The fields a drawing depends on. Nil for a recipe that Codable would refuse because of them.
  init?(_ j: JSON) {
    guard let id = j["id"]?.string, let name = j["name"]?.string,
      let technique = j["technique"]?.string.flatMap({ Technique(rawValue: $0) }),
      let glass = j["glass"]?.string.flatMap({ Glass(rawValue: $0) }),
      let ice = j["ice"]?.string.flatMap({ Ice(rawValue: $0) }),
      let list = j["ingredients"]?.array, let steps = j["steps"]?.array
    else { return nil }
    var ingredients: [RecipeIngredient] = []
    for item in list {
      guard let name = item["name"]?.string else { return nil }
      var amount: Amount?
      if let a = item["amount"] {
        let unit = a["unit"]?.string.flatMap { MeasureUnit(rawValue: $0) }
        if let approx = a["approx"]?.string.flatMap({ Approximation(rawValue: $0) }) {
          amount = .approximate(approx, unit: unit)
        } else {
          guard let value = a["value"]?.number, let unit else { return nil }
          amount = .measured(Measure(value, upTo: a["upTo"]?.number, unit))
        }
      }
      ingredients.append(
        RecipeIngredient(
          name: name, amount: amount, isOptional: item["optional"]?.bool ?? false,
          isGarnish: item["garnish"]?.bool ?? false, note: item["note"]?.string))
    }
    self.init(
      id: id, name: name, source: .user, summary: "", ingredients: ingredients,
      steps: steps.compactMap { $0.string }, technique: technique, glass: glass, ice: ice,
      tags: RecipeTags(baseSpirits: [], flavors: [], strength: .medium))
  }
}
