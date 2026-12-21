import Foundation

/// Where an imported recipe came from: the sender's recipe ID, the revision imported, and the
/// sender's display name if they set one.
public struct ShareOrigin: Codable, Hashable, Sendable {
  public var recipeID: RecipeID
  public var revision: Int
  public var sharedBy: String?

  public init(recipeID: RecipeID, revision: Int, sharedBy: String? = nil) {
    self.recipeID = recipeID
    self.revision = revision
    self.sharedBy = sharedBy
  }
}
