// CGRect and CGPoint, which FoundationEssentials doesn't have (it does have CGFloat).
struct CGPoint: Hashable {
  var x: Double, y: Double
  static let zero = CGPoint(x: 0, y: 0)
}
struct CGRect: Hashable {
  var minX: Double, minY: Double, width: Double, height: Double
  init(x: Double, y: Double, width: Double, height: Double) {
    minX = x
    minY = y
    self.width = width
    self.height = height
  }
  var maxX: Double { minX + width }
  var maxY: Double { minY + height }
}
