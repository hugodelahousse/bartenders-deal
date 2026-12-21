import PhotosUI
import RecipeKit
import SwiftUI

/// The list and the editor use the same recipe ID, so a drink keeps its artwork.
struct MenuScanEntry: Identifiable, Hashable {
  let draft: RecipeDraft
  let recipe: Recipe
  let ingredients: String
  let excerpt: UIImage?
  var id: RecipeID { recipe.id }

  init(_ drink: MenuDrink, photo: CGImage? = nil, id: RecipeID = UserRecipes.newID()) {
    draft = RecipeDraft(menuDrink: drink, id: id)
    recipe = draft.recipe()
    ingredients = drink.ingredients.joined(separator: ", ")
    excerpt = photo.flatMap(drink.excerpt)
  }

  static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
  func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// Keep the current screen until a photo yields drinks. Cancel or a failed rescan
/// leaves the previous results and their saved marks intact.
struct MenuScanButton<Label: View>: View {
  let onScan: ([MenuScanEntry]) -> Void
  @ViewBuilder let label: () -> Label
  @State private var library = false
  @State private var pickerItem: PhotosPickerItem?
  @State private var camera = false
  @State private var capture: UIImage?
  @State private var reading: Task<Void, Never>?
  @State private var problem: String?

  var body: some View {
    // Keep a stable container so showing the spinner does not cancel its own scan.
    ZStack {
      if reading != nil {
        ProgressView().accessibilityLabel("Reading menu")
      } else if UIImagePickerController.isSourceTypeAvailable(.camera) {
        Menu {
          Button("Take Photo", systemImage: "camera") { camera = true }
            .accessibilityIdentifier("menu.camera")
          Button("Choose from Library", systemImage: "photo.on.rectangle") { library = true }
            .accessibilityIdentifier("menu.library")
        } label: {
          label()
        }
      } else {
        Button {
          library = true
        } label: {
          label()
        }
      }
    }
    .photosPicker(isPresented: $library, selection: $pickerItem, matching: .images)
    .onChange(of: pickerItem) { _, item in
      guard let item else { return }
      pickerItem = nil
      read {
        guard let data = try await item.loadTransferable(type: Data.self) else { return nil }
        return UIImage(data: data)
      }
    }
    .fullScreenCover(
      isPresented: $camera,
      onDismiss: {
        guard let image = capture else { return }
        capture = nil
        read { image }
      }
    ) {
      CameraPicker { image in
        capture = image
        camera = false
      }
      .ignoresSafeArea()
    }
    .alert(
      "Couldn’t read menu",
      isPresented: Binding(
        get: { problem != nil }, set: { if !$0 { problem = nil } }
      )
    ) {
      Button("OK", role: .cancel) {}
    } message: {
      Text(problem ?? "")
    }
    .screenshotPending(reading != nil)
    .onDisappear { reading?.cancel() }
  }

  private func read(_ load: @escaping () async throws -> UIImage?) {
    reading = Task {
      defer { reading = nil }
      do {
        guard let image = try await load() else { throw CocoaError(.fileReadCorruptFile) }
        try Task.checkCancellation()
        let result = try await MenuReader.scan(image)
        guard !Task.isCancelled else { return }
        if result.drinks.isEmpty {
          problem = "Try a closer photo that includes drink names and ingredients."
        } else {
          onScan(result.drinks.map { MenuScanEntry($0, photo: result.photo) })
        }
      } catch {
        if !Task.isCancelled { problem = "Choose another photo or try again." }
      }
    }
  }
}

/// Review one recipe at a time and return to the same menu after saving.
struct MenuScanView: View {
  @State var entries: [MenuScanEntry]
  var finish: (Recipe) -> Void = { _ in }
  @State private var selection: MenuScanEntry?
  @State private var saved: [RecipeID: Recipe] = [:]
  @State private var lastSaved: Recipe?

  var body: some View {
    List {
      VStack(alignment: .leading, spacing: Theme.Space.xs) {
        SectionHeader("Drinks", detail: "\(entries.count)")
        Text("Choose a drink to review its estimated recipe.")
          .textStyle(.meta).foregroundStyle(.textSecondary)
      }
      .padding(.horizontal, Theme.Space.xs)
      .pageListChrome()
      ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
        let added = saved[entry.id]
        Button {
          selection = entry
        } label: {
          RecipeListRow(
            recipe: added ?? entry.recipe, line: (Text(entry.ingredients), entry.ingredients)
          ) {
            if added != nil {
              Image(systemName: "checkmark").foregroundStyle(.accent).accessibilityLabel("Saved")
            } else {
              Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.textTertiary)
                .accessibilityHidden(true)
            }
          }
        }
        .buttonStyle(.plain)
        .disabled(added != nil)
        .accessibilityIdentifier("menu.drink.\(index)")
        .pageListRow()
      }
    }
    .pageList()
    .navigationTitle("Scan Menu")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        MenuScanButton { next in
          saved.removeAll()
          entries = next
        } label: {
          Label("New Photo", systemImage: "camera.rotate")
        }
      }
      if let lastSaved {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { finish(lastSaved) }
        }
      }
    }
    .sheet(item: $selection) { item in
      RecipeEditorView(draft: item.draft, menuPhoto: item.excerpt) { recipe in
        saved[item.id] = recipe
        lastSaved = recipe
      }
      .lowLightTheme()
    }
  }
}

#if DEBUG || AUTOMATION
enum MenuScanRoute {
  static let drinks = [
    MenuDrink(
      name: "Southside", ingredients: ["gin", "mint", "lime", "simple syrup"],
      source: "gin, mint, lime, simple syrup"),
    MenuDrink(
      name: "Paloma", ingredients: ["tequila", "grapefruit", "lime", "soda"],
      source: "tequila, grapefruit, lime, soda"),
    MenuDrink(
      name: "Boulevardier", ingredients: ["bourbon", "campari", "sweet vermouth"],
      source: "bourbon, Campari, sweet vermouth"),
  ]

  static let entries = drinks.enumerated().map { MenuScanEntry($1, id: "user.menu.\($0)") }
}
#endif
