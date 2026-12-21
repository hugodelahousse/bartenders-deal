import Testing
import UIKit
import UniformTypeIdentifiers

@testable import AppFeatures

/// The photo picker is built through the Objective-C runtime (PhotosUI isn't linked, #199): check
/// it's the real picker, wired to our delegate. Don't import PhotosUI here, so this loads it too.
@MainActor
struct PhotoLibraryPickerTests {
  @Test func buildsThePhotosUIPicker() throws {
    var finished: [PickedPhoto?] = []
    let coordinator = PhotoLibraryPicker.Coordinator { finished.append($0) }
    let picker = try #require(PhotosUILoader.makePicker(delegate: coordinator))
    #expect(NSStringFromClass(type(of: picker)) == "PHPickerViewController")
    // Read back as Objective-C: PhotosUI's Swift `delegate` only handles delegates set from Swift.
    #expect(picker.value(forKey: "delegate") as? NSObject === coordinator)
    #expect(coordinator.responds(to: NSSelectorFromString("picker:didFinishPicking:")))
    // Cancel: no results.
    coordinator.picker(picker, didFinishPicking: [])
    #expect(finished.count == 1)
    #expect(finished.allSatisfy { $0 == nil })
  }

  @Test func readsThePickedImage() async throws {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let png = try #require(
      UIGraphicsImageRenderer(size: CGSize(width: 4, height: 3), format: format).image {
        context in
        UIColor.red.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 4, height: 3))
      }.pngData())
    let provider = NSItemProvider(item: png as NSData, typeIdentifier: UTType.png.identifier)
    let image = try #require(try await PickedPhoto(provider: provider).image())
    #expect(image.size == CGSize(width: 4, height: 3))
  }
}
