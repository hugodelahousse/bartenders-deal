import RecipeKit

struct BookPageState {
  enum Start {
    case cover
    case firstPage
    case recipe(RecipeID)
  }

  enum Direction: Int {
    case previous = -1
    case next = 1
  }

  private(set) var recipeIDs: [RecipeID]
  private(set) var index = 0
  private(set) var isOpen = false

  init(recipeIDs: [RecipeID], start: Start = .cover) {
    self.recipeIDs = recipeIDs
    switch start {
    case .cover: break
    case .firstPage: open()
    case .recipe(let id):
      index = recipeIDs.firstIndex(of: id) ?? 0
      open()
    }
  }

  var currentID: RecipeID? { recipeIDs.isEmpty ? nil : recipeIDs[index] }

  mutating func open() {
    isOpen = !recipeIDs.isEmpty
  }

  mutating func updateRecipes(_ ids: [RecipeID]) {
    let current = currentID
    recipeIDs = ids
    index = current.flatMap { ids.firstIndex(of: $0) } ?? min(index, max(0, ids.count - 1))
    if ids.isEmpty { isOpen = false }
  }

  func neighbor(_ direction: Direction) -> RecipeID? {
    let target = index + direction.rawValue
    guard isOpen, recipeIDs.indices.contains(target) else { return nil }
    return recipeIDs[target]
  }

  func shouldSnap(_ direction: Direction, progress: Double) -> Bool {
    progress >= 0.35 && neighbor(direction) != nil
  }

  mutating func turn(_ direction: Direction) {
    guard neighbor(direction) != nil else { return }
    index += direction.rawValue
  }
}
