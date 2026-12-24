import AVFoundation
import SwiftUI
import UIKit

/// The system camera, for one still photo. Asks for access first; without it the system camera is
/// only a black screen, so this says why and offers Settings instead (#187).
struct CameraPicker: View {
  /// The photo, or `nil` when cancelled.
  let onFinish: (UIImage?) -> Void
  @State private var access: AVAuthorizationStatus

  init(
    access: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video),
    onFinish: @escaping (UIImage?) -> Void
  ) {
    self.onFinish = onFinish
    _access = State(initialValue: access)
  }

  var body: some View {
    switch access {
    case .authorized:
      SystemCamera(onFinish: onFinish).ignoresSafeArea()
    case .notDetermined:
      Color.dsBackground.ignoresSafeArea()
        .task {
          access = await AVCaptureDevice.requestAccess(for: .video) ? .authorized : .denied
        }
    default:
      denied
    }
  }

  private var denied: some View {
    NavigationStack {
      ScrollView {
        EmptyState(
          String(localized: "Camera access is off"),
          message: String(
            localized: """
              Turn on Camera for Last Word in Settings, or go back and choose a photo from \
              your library.
              """),
          actionTitle: String(localized: "Open Settings")
        ) {
          guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
          UIApplication.shared.open(url)
        }
        .padding(.top, Theme.Space.xxl)
      }
      .background(Color.dsBackground)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { onFinish(nil) }
        }
      }
    }
    .lowLightTheme()
  }
}

private struct SystemCamera: UIViewControllerRepresentable {
  let onFinish: (UIImage?) -> Void

  func makeUIViewController(context: Context) -> UIImagePickerController {
    let picker = UIImagePickerController()
    picker.sourceType = .camera
    picker.cameraCaptureMode = .photo
    picker.delegate = context.coordinator
    return picker
  }

  func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

  func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

  final class Coordinator: NSObject, UIImagePickerControllerDelegate,
    UINavigationControllerDelegate
  {
    let onFinish: (UIImage?) -> Void
    init(onFinish: @escaping (UIImage?) -> Void) { self.onFinish = onFinish }

    func imagePickerController(
      _ picker: UIImagePickerController,
      didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) {
      onFinish(info[.originalImage] as? UIImage)
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onFinish(nil) }
  }
}
