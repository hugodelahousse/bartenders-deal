import Foundation
import UIKit

/// A menu lists flavors, often without measures. Keep the transcription separate from
/// the proposed recipe so the person reviewing it can see what the guesses are based on.
struct MenuDrink: Equatable, Sendable {
  let name: String
  let ingredients: [String]
  let source: String
  var box: CGRect = .zero

  /// Vision uses a bottom-left origin. Show only this entry to check the spelling
  /// and flavor cues. The image never becomes part of a saved recipe.
  func excerpt(from photo: CGImage) -> UIImage? {
    let width = CGFloat(photo.width), height = CGFloat(photo.height)
    let rect = CGRect(
      x: box.minX * width, y: (1 - box.maxY) * height,
      width: box.width * width, height: box.height * height)
    return photo.cropping(to: rect.insetBy(dx: -10, dy: -6)).map { UIImage(cgImage: $0) }
  }
}

enum MenuReader {
  static func scan(_ photo: UIImage) async throws -> (photo: CGImage, drinks: [MenuDrink]) {
    guard let upright = LabelReader.upright(photo, maxPixels: 2400) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    let lines = try await LabelReader.read(upright, vocabulary: vocabulary.sorted())
    try Task.checkCancellation()
    return (upright, drinks(in: lines))
  }

  /// Vision may interleave columns. Look down from each heading, following its left edge
  /// (or its center for centered menus) until a price, another heading or white space.
  static func drinks(in lines: [ScanText]) -> [MenuDrink] {
    let rows = lines.sorted { $0.box.midY > $1.box.midY }
    var drinks: [MenuDrink] = []
    var used: Set<Int> = []
    for (index, row) in rows.enumerated() where !used.contains(index) {
      var title = row.text.trimmingCharacters(in: .whitespaces)
      var detail: [String] = []
      if let divider = title.range(of: #":\s+|\s+[–—-]\s+"#, options: .regularExpression),
        hasList(String(title[divider.upperBound...]))
      {
        detail.append(unpriced(String(title[divider.upperBound...])))
        title = String(title[..<divider.lowerBound])
      }
      guard !title.hasSuffix(",") else { continue }
      title = unpriced(title, heading: true).trimmingCharacters(in: .alphanumerics.inverted)
      guard !title.lowercased().hasPrefix("by "), title.count <= 80,
        title.contains(where: \.isLetter), !title.contains(where: { ",;•/|·".contains($0) })
      else { continue }

      var bodyRows: [Int] = []
      var bounds = row.box
      var previous = row.box
      let following = detail.isEmpty ? rows.indices.suffix(from: index + 1) : rows.indices.suffix(0)
      for next in following {
        let line = rows[next]
        let box = line.box
        let height = max(previous.height, box.height)
        if previous.minY - box.maxY > 1.25 * height { break }
        guard previous.midY - box.midY > 0.35 * height,
          abs(box.minX - row.box.minX) < 0.045 || abs(box.midX - row.box.midX) < 0.04
        else { continue }
        let text = line.text.trimmingCharacters(in: .whitespaces)
        if text.lowercased().hasPrefix("by ") {
          previous = box
          continue
        }
        let content = unpriced(text)
        if content.isEmpty || content.contains(": ") || content.contains(" — ") { break }
        if (isHeading(content) || detail.isEmpty) && !hasList(content)
          && detail.last?.hasSuffix(",") != true
          && detail.last?.hasSuffix("-") != true
        {
          break
        }
        bodyRows.append(next)
        bounds = bounds.union(box)
        detail.append(content)
        if content != text || detail.count >= 6 { break }
        previous = box
      }
      guard detail.contains(where: hasList) else { continue }
      let parts = ingredients(in: detail)
      guard parts.count >= 2, parts.count <= 16,
        parts.contains(where: { MenuRecipe.isDrinkIngredient($0) })
      else { continue }
      used.formUnion(bodyRows)
      let display =
        title == title.uppercased() ? title.capitalized : RecipeAssembler.capitalized(title)
      drinks.append(
        MenuDrink(
          name: display, ingredients: parts, source: detail.joined(separator: " "), box: bounds))
    }
    return drinks
  }

  private static func isHeading(_ text: String) -> Bool {
    text.first(where: \.isLetter)?.isUppercase == true
  }

  private static func unpriced(_ text: String, heading: Bool = false) -> String {
    // A bare trailing number can belong to the name, as in French 75.
    if heading, let suffix = text.split(separator: " ").last, let n = Int(suffix), n > 30 {
      return text
    }
    return text.replacingOccurrences(
      of: #"(?:^|\s+|\s*[$€£])[$€£]?[1Il]?\d{1,3}(?:[.,]\d{2})?[-–.]*$"#, with: "",
      options: .regularExpression)
  }

  private static func hasList(_ text: String) -> Bool {
    text.contains { ",;•/|·&".contains($0) }
  }

  private static func ingredients(in lines: [String]) -> [String] {
    var list = ""
    for line in lines {
      let next = IngredientMatcher.fold(line)
      if list.hasSuffix("-") {
        // A wrap inside a word ("choco- late") versus two flavors ("coconut- vanilla").
        list.removeLast()
        let last = list.split(whereSeparator: { !$0.isLetter }).last ?? ""
        if vocabulary.contains(String(last)) { list += "," }
      } else if !list.isEmpty {
        // A missing comma between rows is common. Keep compound names like "dry vermouth".
        let last = list.split(whereSeparator: { !$0.isLetter }).last ?? ""
        let modifiers = [
          "dry", "sweet", "blanc", "white", "red", "fresh", "simple", "orange", "lime", "lemon",
        ]
        let noun = next.prefix(while: \.isLetter)
        // French puts the adjective after ("citron vert", "vermouth rouge") and joins with "de"
        // ("sirop de / sucre").
        let frenchNouns = ["citron", "rhum", "vermouth", "vin", "the", "sirop", "jus", "liqueur"]
        let frenchAdjectives = [
          "vert", "verte", "blanc", "blanche", "rouge", "sec", "ambre", "vieux", "noir", "brun",
        ]
        let compound =
          modifiers.contains(String(last))
          && ["vermouth", "wine", "juice", "syrup", "liqueur", "brandy", "rum", "bitters"].contains(
            String(noun))
          || frenchNouns.contains(String(last)) && frenchAdjectives.contains(String(noun))
          || ["de", "d", "du", "au", "aux", "a"].contains(String(last))
        list += compound ? " " : ","
      }
      list += next
    }
    return list.replacingOccurrences(of: " and ", with: ",").replacingOccurrences(
      of: " et ", with: ","
    )
    .replacingOccurrences(of: #"(?<!\d)/|/(?!\d)"#, with: ",", options: .regularExpression)
    .components(separatedBy: CharacterSet(charactersIn: ",;•|·&"))
    .map { $0.trimmingCharacters(in: .alphanumerics.inverted) }
    .filter { $0.contains(where: \.isLetter) }
    .map(correct)
  }

  /// Guide Vision with common bar words, then repair only unambiguous, similar-length
  /// substitutions. Preserve unfamiliar infusions, brands and house ingredients.
  private static let vocabulary: Set<String> = [
    "vodka", "rum", "gin", "mezcal", "tequila", "bourbon", "whiskey", "whisky", "rye",
    "brandy", "cognac", "pisco", "scotch", "amaro", "aperol", "campari", "vermouth",
    "bitters", "liqueur", "blanc", "blanco", "bianco", "syrup", "shrub", "honey", "agave",
    "lemon", "lime", "orange", "grapefruit", "pineapple", "mandarin", "rhubarb", "carrot",
    "coconut", "banana", "berry", "cucumber", "citrus", "vanilla", "cinnamon", "cilantro",
    "ginger", "chocolate", "eggwhite", "coffee", "matcha", "mint", "basil", "tonic",
    "soda", "cider", "champagne", "prosecco", "juice", "cream", "sugar", "lavender",
    // French menus (#247), folded like the lines they correct
    "rhum", "liqueur", "sirop", "citron", "pamplemousse", "ananas", "fraise", "framboise",
    "menthe", "basilic", "gingembre", "concombre", "vanille", "cannelle", "miel", "sucre",
    "cafe", "chocolat", "coco", "peche", "poire", "pomme", "cassis", "sureau", "violette",
    "romarin", "thym", "limonade", "gazeuse", "rouge", "creme", "passion", "cidre", "absinthe",
    "pastis", "chartreuse", "armagnac", "calvados", "amaretto", "orgeat", "agrumes", "rhubarbe",
  ]

  private static func correct(_ phrase: String) -> String {
    let phrase = phrase.replacingOccurrences(
      of: #"\b(?:1[1i]|[lI]1)\s*(?=[a-z])"#, with: "li", options: .regularExpression)
    return phrase.split(separator: " ").map { part -> String in
      let word = String(part)
      guard !vocabulary.contains(word), word.count >= 4 || word.hasPrefix("gi"),
        word.allSatisfy(\.isLetter)
      else { return word }
      let matches = vocabulary.filter { candidate in
        candidate.count == word.count
          && zip(candidate, word).filter { $0 != $1 }.count <= (word.count >= 7 ? 2 : 1)
      }
      return matches.count == 1 ? matches.first! : word
    }.joined(separator: " ")
  }
}
