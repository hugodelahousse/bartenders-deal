// What the renderer's files use from Foundation and CoreGraphics, for Embedded Swift, which has
// neither. SwiftPM finds this module first, so the app's files compile here as they are.
@_exported import WASILibc

public struct CGPoint: Hashable, Sendable {
  public var x: Double, y: Double
  public static let zero = CGPoint(x: 0, y: 0)
  public init(x: Double, y: Double) {
    self.x = x
    self.y = y
  }
}

public struct CGRect: Hashable, Sendable {
  public var minX: Double, minY: Double, width: Double, height: Double
  public init(x: Double, y: Double, width: Double, height: Double) {
    minX = x
    minY = y
    self.width = width
    self.height = height
  }
  public var maxX: Double { minX + width }
  public var maxY: Double { minY + height }
}

/// A recipe's source link: kept as its text, never followed here.
public typealias URL = String

/// Nothing is coded here (the module reads JSON itself, `JSON.swift`), so the app's types only
/// need the name.
public protocol Codable {}

extension String {
  public func replacingOccurrences(of target: String, with replacement: String) -> String {
    let s = Array(utf8), t = Array(target.utf8), r = Array(replacement.utf8)
    guard !t.isEmpty, s.count >= t.count else { return self }
    var out: [UInt8] = [], i = 0
    out.reserveCapacity(s.count)
    while i < s.count {
      if s[i] == t[0], i + t.count <= s.count, s[i..<(i + t.count)].elementsEqual(t) {
        out += r
        i += t.count
      } else {
        out.append(s[i])
        i += 1
      }
    }
    return String(decoding: out, as: UTF8.self)
  }

  /// The standard library's substring search, which Embedded Swift doesn't have.
  public func contains(_ other: String) -> Bool {
    let s = Array(utf8), t = Array(other.utf8)
    guard !t.isEmpty else { return true }
    guard s.count >= t.count else { return false }
    for i in 0...(s.count - t.count)
    where s[i] == t[0] && s[i..<(i + t.count)].elementsEqual(t) { return true }
    return false
  }
}
