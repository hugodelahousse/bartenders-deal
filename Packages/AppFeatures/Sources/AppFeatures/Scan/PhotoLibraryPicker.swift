import ObjectiveC
import SwiftUI
import UniformTypeIdentifiers

// The system photo picker (PhotosUI's `PHPickerViewController`, what SwiftUI's `PhotosPicker`
// shows), loaded the first time it's shown instead of linked. Linking PhotosUI makes every launch
// load ~260 more system libraries before `main`: most of the app's cold launch (#199). Don't
// `import PhotosUI` in the app's sources; `scripts/check` fails if one does.

extension View {
  /// Presents the photo library (images only, one photo) while `isPresented` is true, like
  /// `photosPicker(isPresented:selection:matching: .images)`. `onPick` gets the chosen photo, not
  /// called on cancel.
  func photoLibraryPicker(
    isPresented: Binding<Bool>, onPick: @escaping (PickedPhoto) -> Void
  ) -> some View {
    sheet(isPresented: isPresented) {
      PhotoLibraryPicker { photo in
        isPresented.wrappedValue = false
        if let photo { onPick(photo) }
      }
      .ignoresSafeArea()
    }
    .task { await PhotosUILoader.preload() }
  }
}

/// A photo chosen in the photo library picker. Reading it may download it from iCloud.
struct PickedPhoto: @unchecked Sendable {  // NSItemProvider is thread-safe
  let provider: NSItemProvider

  /// The photo's original image data, decoded.
  func image() async throws -> UIImage? {
    let data: Data = try await withCheckedThrowingContinuation { done in
      _ = provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) {
        data, error in
        if let data {
          done.resume(returning: data)
        } else {
          done.resume(throwing: error ?? CocoaError(.fileReadUnknown))
        }
      }
    }
    return UIImage(data: data)
  }
}

struct PhotoLibraryPicker: UIViewControllerRepresentable {
  let onFinish: (PickedPhoto?) -> Void

  func makeUIViewController(context: Context) -> UIViewController {
    if let picker = PhotosUILoader.makePicker(delegate: context.coordinator) { return picker }
    // PhotosUI is a public system framework, so this doesn't happen; don't leave a blank sheet.
    Task { @MainActor in onFinish(nil) }
    return UIViewController()
  }

  func updateUIViewController(_ controller: UIViewController, context: Context) {}

  func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

  /// The picker's `PHPickerViewControllerDelegate`, by selector.
  @MainActor
  final class Coordinator: NSObject {
    let onFinish: (PickedPhoto?) -> Void
    init(onFinish: @escaping (PickedPhoto?) -> Void) { self.onFinish = onFinish }

    /// `picker(_:didFinishPicking:)`: `results` are `PHPickerResult`s, empty on cancel.
    @objc(picker:didFinishPicking:)
    func picker(_ picker: UIViewController, didFinishPicking results: [NSObject]) {
      let provider = results.first?.value(forKey: "itemProvider") as? NSItemProvider
      onFinish(provider.map(PickedPhoto.init))
    }
  }
}

/// Builds PhotosUI's picker through the Objective-C runtime after loading the framework.
@MainActor
enum PhotosUILoader {
  private nonisolated static let isLoaded =
    dlopen("/System/Library/Frameworks/PhotosUI.framework/PhotosUI", RTLD_NOW) != nil

  /// Loads PhotosUI off the main actor, so the first tap doesn't wait for it. Called when a screen
  /// that offers the picker appears.
  @concurrent nonisolated static func preload() async { _ = isLoaded }

  /// A `PHPickerViewController` for one image, or nil if PhotosUI couldn't be loaded.
  static func makePicker(delegate: PhotoLibraryPicker.Coordinator) -> UIViewController? {
    guard isLoaded,
      let configurationClass = NSClassFromString("PHPickerConfiguration") as? NSObject.Type,
      let filterClass: AnyObject = NSClassFromString("PHPickerFilter"),
      let pickerClass = NSClassFromString("PHPickerViewController"),
      let delegateProtocol = objc_getProtocol("PHPickerViewControllerDelegate")
    else { return nil }
    // `PHPickerConfiguration()`: no photo library, so no Photos access; picks one item.
    let configuration = configurationClass.init()
    let images = filterClass.perform(NSSelectorFromString("imagesFilter"))?.takeUnretainedValue()
    configuration.setValue(images, forKey: "filter")
    // `PHPickerViewController(configuration:)`: declare the initializer through a protocol so
    // Swift sends alloc + initWithConfiguration: with the right ownership.
    class_addProtocol(pickerClass, PickerInitializer.self)
    class_addProtocol(PhotoLibraryPicker.Coordinator.self, delegateProtocol)
    guard let pickerType = pickerClass as? PickerInitializer.Type,
      let picker = pickerType.init(configuration: configuration) as? UIViewController
    else { return nil }
    picker.setValue(delegate, forKey: "delegate")
    return picker
  }
}

/// `-[PHPickerViewController initWithConfiguration:]`.
@objc private protocol PickerInitializer: NSObjectProtocol {
  init(configuration: AnyObject)
}
