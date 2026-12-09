import ImageIO
import SwiftUI
import UIKit

enum BookMaterial: String, CaseIterable, Identifiable, Sendable {
  case coverFront = "cover-front"
  case coverSpine = "cover-spine"
  case pagePaper = "page-paper"
  case foreEdge = "fore-edge"
  case endpaper
  case ribbon

  var id: Self { self }

  var title: String {
    switch self {
    case .coverFront: "Front cover"
    case .coverSpine: "Spine"
    case .pagePaper: "Page paper"
    case .foreEdge: "Fore-edge"
    case .endpaper: "Endpaper"
    case .ribbon: "Ribbon"
    }
  }

  var capInsets: UIEdgeInsets {
    switch self {
    case .pagePaper: .init(top: 16, left: 16, bottom: 16, right: 16)
    case .foreEdge: .init(top: 4, left: 16, bottom: 4, right: 16)
    default: .zero
    }
  }
}

struct BookTextureRequest: Equatable, Sendable {
  let material: BookMaterial
  let width: CGFloat
  let height: CGFloat
}

struct BookTextures: Sendable {
  var images: [BookMaterial: UIImage] = [:]

  static func load(_ requests: [BookTextureRequest], scale: CGFloat) async -> Self {
    let worker = Task.detached(priority: .userInitiated) {
      var textures = BookTextures()
      for request in requests {
        guard !Task.isCancelled else { break }
        textures.images[request.material] = decode(request, scale: scale)
      }
      return textures
    }
    return await withTaskCancellationHandler {
      await worker.value
    } onCancel: {
      worker.cancel()
    }
  }

  private static func decode(_ request: BookTextureRequest, scale: CGFloat) -> UIImage? {
    guard let asset = NSDataAsset(name: request.material.rawValue, bundle: .module),
      let source = CGImageSourceCreateWithData(asset.data as CFData, nil),
      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let width = properties[kCGImagePropertyPixelWidth] as? CGFloat,
      let height = properties[kCGImagePropertyPixelHeight] as? CGFloat,
      width > 0, height > 0
    else { return nil }

    let ratio = min(request.width * scale / width, request.height * scale / height, 1)
    let maxPixel = max(1, Int((max(width, height) * ratio).rounded(.down)))
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: maxPixel,
    ]
    guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    else { return nil }

    let caps = request.material.capInsets
    let x = CGFloat(thumbnail.width) / width * 3 / scale
    let y = CGFloat(thumbnail.height) / height * 3 / scale
    return UIImage(cgImage: thumbnail, scale: scale, orientation: .up)
      .resizableImage(
        withCapInsets: .init(
          top: caps.top * y, left: caps.left * x, bottom: caps.bottom * y, right: caps.right * x),
        resizingMode: .stretch
      )
  }

  @ViewBuilder
  func material(_ material: BookMaterial, swatch: Bool = false) -> some View {
    if let image = images[material] {
      let source = Image(uiImage: image)
      if swatch {
        source.resizable().scaledToFit().accessibilityHidden(true)
      } else {
        let caps = image.capInsets
        source.resizable(
          capInsets: .init(
            top: caps.top, leading: caps.left, bottom: caps.bottom, trailing: caps.right),
          resizingMode: .stretch
        )
        .accessibilityHidden(true)
      }
    } else {
      Color.clear.accessibilityHidden(true)
    }
  }
}

extension EnvironmentValues {
  @Entry var preloadedBookTextures: BookTextures?
}

struct BookTextureScope<Content: View>: View {
  let requests: [BookTextureRequest]
  @ViewBuilder let content: (BookTextures) -> Content

  @Environment(\.displayScale) private var displayScale
  @Environment(\.preloadedBookTextures) private var preloaded
  @State private var loaded: BookTextures?

  private struct Target: Equatable {
    let requests: [BookTextureRequest]
    let scale: CGFloat
  }

  var body: some View {
    let target = Target(requests: requests, scale: displayScale)
    content(preloaded ?? loaded ?? BookTextures())
      .screenshotPending(preloaded == nil && loaded == nil)
      .task(id: target) {
        guard preloaded == nil else { return }
        loaded = nil
        let textures = await BookTextures.load(target.requests, scale: target.scale)
        if !Task.isCancelled { loaded = textures }
      }
  }
}
