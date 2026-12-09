import Foundation
import SwiftData

/// Imports the bundled seeds into SwiftData. Safe to run on every launch: it only
/// inserts missing seed recipes and updates ones whose seed revision is newer.
public enum SeedImporter {
  public struct Result: Equatable, Sendable {
    public var inserted = 0
    public var updated = 0
    public var unchanged = 0
    /// Stored seed recipes that the current seed no longer contains (e.g. IBA
    /// retired a drink). They're left in place so nothing a user saved disappears.
    public var orphaned: [RecipeID] = []

    static func += (lhs: inout Result, rhs: Result) {
      lhs.inserted += rhs.inserted
      lhs.updated += rhs.updated
      lhs.unchanged += rhs.unchanged
      lhs.orphaned = (lhs.orphaned + rhs.orphaned).sorted()
    }
  }

  /// Imports every seed shipped with RecipeKit (IBA and common cocktails).
  @discardableResult
  public static func importBundledSeed(into context: ModelContext) throws -> Result {
    var total = Result()
    for seed in BundledSeed.allCases {
      total += try importSeed(SeedCatalog.bundled(seed), into: context)
    }
    return total
  }

  @discardableResult
  public static func importSeed(
    _ catalog: SeedCatalog, into context: ModelContext, now: Date = .now
  ) throws -> Result {
    let seedSources = Set(catalog.recipes.map(\.source.rawValue))
    let all = try context.fetch(FetchDescriptor<RecipeRecord>())
    let existing = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

    var result = Result()
    var seen = Set<RecipeID>()
    for recipe in catalog.recipes {
      guard seen.insert(recipe.id).inserted else { continue }
      if let record = existing[recipe.id] {
        if recipe.revision > record.revision {
          try record.update(from: recipe, now: now)
          result.updated += 1
        } else {
          result.unchanged += 1
        }
      } else {
        context.insert(try RecipeRecord(recipe, now: now))
        result.inserted += 1
      }
    }
    result.orphaned =
      all
      .filter { seedSources.contains($0.source) && !seen.contains($0.id) }
      .map(\.id)
      .sorted()

    if context.hasChanges {
      try context.save()
    }
    return result
  }
}
