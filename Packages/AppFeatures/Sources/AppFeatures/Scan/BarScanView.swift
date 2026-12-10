import CatalogKit
import PhotosUI
import SwiftUI

/// Scan your bar (#107): photograph the shelf (or pick a photo), the labels are read on this
/// iPhone and matched to the catalog, and a checklist adds the confirmed bottles to the current
/// bar.
struct BarScanView: View {
  @State private var model: BarScanModel
  @State private var pickerItem: PhotosPickerItem?
  @State private var isTakingPhoto = false
  @Environment(\.dismiss) private var dismiss

  init(model: BarScanModel) {
    _model = State(initialValue: model)
  }

  var body: some View {
    NavigationStack {
      content
        .background(Color.dsBackground)
        .navigationTitle("Scan Your Bar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { dismiss() }
          }
          if model.phase == .review {
            ToolbarItem(placement: .topBarTrailing) {
              Button("New Photo", systemImage: "camera.rotate") { model.startOver() }
                .accessibilityIdentifier("scan.restart")
            }
          }
        }
    }
    .onChange(of: pickerItem) { _, item in
      guard let item else { return }
      pickerItem = nil
      Task {
        guard let data = try? await item.loadTransferable(type: Data.self),
          let image = UIImage(data: data)
        else { return }
        await model.scan(image)
      }
    }
    .fullScreenCover(isPresented: $isTakingPhoto) {
      CameraPicker { image in
        isTakingPhoto = false
        if let image { Task { await model.scan(image) } }
      }
      .ignoresSafeArea()
    }
  }

  @ViewBuilder private var content: some View {
    switch model.phase {
    case .choosing: choosing
    case .reading: reading
    case .review:
      if model.result.findings.isEmpty { nothingFound } else { review }
    case .failed(let message):
      retry("Couldn't read the photo", message: message)
    }
  }

  // MARK: Choosing

  private var choosing: some View {
    ScrollView {
      VStack(spacing: Theme.Space.xxl) {
        EmptyState(
          "Photograph your shelf", systemImage: "camera.viewfinder",
          message:
            "Line the bottles up with their labels facing you. They're read on this iPhone and "
            + "matched to the catalog; you choose what goes into \(model.barName).")
        VStack(spacing: Theme.Space.m) {
          if model.isCameraAvailable {
            Button {
              isTakingPhoto = true
            } label: {
              Label("Take Photo", systemImage: "camera").frame(maxWidth: .infinity)
            }
            .buttonStyle(.primaryAction)
            .accessibilityIdentifier("scan.camera")
          }
          PhotosPicker(selection: $pickerItem, matching: .images) {
            Label("Choose from Library", systemImage: "photo.on.rectangle")
              .frame(maxWidth: .infinity)
          }
          .buttonStyle(.secondaryAction)
          .accessibilityIdentifier("scan.library")
        }
      }
      .padding(Theme.Space.gutter)
      .padding(.top, Theme.Space.xxl)
    }
  }

  // MARK: Reading

  private var reading: some View {
    VStack(spacing: Theme.Space.xl) {
      photo(height: 240)
      HStack(spacing: Theme.Space.s) {
        ProgressView()
        Text("Reading labels…").textStyle(.body).foregroundStyle(.textSecondary)
      }
      Spacer()
    }
    .padding(Theme.Space.gutter)
  }

  // MARK: Review

  private var review: some View {
    let findings = model.findings
    let new = findings.filter { !model.isInBar($0) }
    let count = findings.count
    return List {
      Section {
        HStack(alignment: .top, spacing: Theme.Space.l) {
          photo(height: 110)
            .frame(width: 110)
          VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text("\(count) \(count == 1 ? "bottle" : "bottles") found")
              .textStyle(.title2)
              .foregroundStyle(.textPrimary)
              .accessibilityAddTraits(.isHeader)
            Text("Untick anything that's wrong. Only what's ticked goes into \(model.barName).")
              .textStyle(.meta)
              .foregroundStyle(.textSecondary)
          }
        }
        .listRowBackground(Color.clear)
        .listRowInsets(.init(top: 0, leading: 0, bottom: Theme.Space.s, trailing: 0))
      }
      Section {
        ForEach(findings) { finding in
          FindingRow(
            finding: finding, isInBar: model.isInBar(finding),
            isSelected: model.selected.contains(finding.key), barName: model.barName
          ) {
            withAnimation(Theme.Motion.snappy) { model.toggle(finding) }
          }
        }
      } footer: {
        if !model.result.unrecognized.isEmpty {
          let texts = model.result.unrecognized.map { "“\($0.text)”" }
          Text(
            "Couldn't place \(texts.joined(separator: ", ")). Add those from Ingredients."
          )
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
        } else if new.isEmpty {
          Text("Everything here is already in \(model.barName).")
            .textStyle(.meta)
            .foregroundStyle(.textSecondary)
        }
      }
    }
    .scrollContentBackground(.hidden)
    .safeAreaInset(edge: .bottom) {
      let adding = model.toAdd.count
      Button {
        model.addSelected()
        dismiss()
      } label: {
        Text(adding == 0 ? "Nothing to Add" : "Add \(adding) to \(model.barName)")
          .frame(maxWidth: .infinity)
          .contentTransition(.numericText())
      }
      .buttonStyle(.primaryAction)
      .disabled(adding == 0)
      .accessibilityIdentifier("scan.add")
      .padding(.horizontal, Theme.Space.gutter)
      .padding(.bottom, Theme.Space.s)
    }
  }

  private var nothingFound: some View {
    retry(
      "No bottles recognized",
      message:
        model.result.unrecognized.isEmpty
        ? "No label text in that photo. Get closer, with the labels facing the camera."
        : "Read \(model.result.unrecognized.map { "“\($0.text)”" }.joined(separator: ", ")), "
          + "but none of it matches the catalog. Try a closer photo, or add bottles from Ingredients."
    )
  }

  private func retry(_ title: String, message: String) -> some View {
    ScrollView {
      VStack(spacing: Theme.Space.xl) {
        if model.photo != nil { photo(height: 180) }
        EmptyState(title, systemImage: "text.viewfinder", message: message)
        Button("Try Another Photo") { model.startOver() }
          .buttonStyle(.secondaryAction)
          .accessibilityIdentifier("scan.retry")
      }
      .padding(Theme.Space.gutter)
    }
  }

  @ViewBuilder private func photo(height: CGFloat) -> some View {
    if let photo = model.photo {
      Color.dsSurface
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .overlay { Image(uiImage: photo).resizable().scaledToFill() }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.surface))
        .accessibilityLabel("Your photo")
    }
  }
}

private struct FindingRow: View {
  let finding: BarScanMatcher.Finding
  let isInBar: Bool
  let isSelected: Bool
  let barName: String
  let toggle: () -> Void

  var body: some View {
    Button(action: toggle) {
      HStack(spacing: Theme.Space.m) {
        ScanThumbnail(item: finding.item)
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
          if finding.source == .guess, !isInBar {
            Text("Best guess").textStyle(.eyebrow).foregroundStyle(.accent)
          }
          Text(finding.item.name).textStyle(.label).foregroundStyle(.textPrimary)
          Text("“\(finding.evidence)”")
            .textStyle(.meta)
            .foregroundStyle(.textSecondary)
            .lineLimit(2)
        }
        Spacer(minLength: Theme.Space.s)
        if isInBar {
          Text("In \(barName)")
            .textStyle(.meta)
            .foregroundStyle(.textTertiary)
        } else {
          Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            .font(.title2)
            .foregroundStyle(isSelected ? Color.accent : Color.textTertiary)
            .contentTransition(.symbolEffect(.replace))
        }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(isInBar)
    .listRowBackground(Color.dsSurface)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(isSelected && !isInBar ? .isSelected : [])
    .accessibilityHint(isInBar ? "Already in \(barName)" : "")
    .accessibilityIdentifier("scan.row.\(finding.item.id)")
  }
}

/// A catalog item's bottle art, small, in the app's art style.
private struct ScanThumbnail: View {
  let item: CatalogItem
  private let height: CGFloat = 56
  @Environment(\.plateRendersSynchronously) private var synchronous
  @State private var loaded: (art: CatalogArt, image: UIImage?)?

  var body: some View {
    let art = CatalogArt(item, height: height, style: Appearance.shared.current)
    let finished = loaded?.art == art
    let image = finished ? loaded?.image : (synchronous ? art.loadNow() : art.cached())
    Group {
      if let image {
        Image(uiImage: image).resizable().scaledToFit()
      } else {
        Image(systemName: "wineglass").foregroundStyle(.textTertiary)
      }
    }
    .frame(width: 40, height: height)
    .accessibilityHidden(true)
    .task(id: art) {
      guard art.exists, image == nil else { return }
      let image = await art.load()
      guard !Task.isCancelled else { return }
      loaded = (art, image)
    }
    .screenshotPending(art.exists && image == nil && !finished)
  }
}

/// The system camera, for one still photo.
private struct CameraPicker: UIViewControllerRepresentable {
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
