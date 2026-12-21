// swift-tools-version: 6.2
import PackageDescription

// Shared by the app (through AppFeatures) and the ShareExtension target (#205): the inbox a shared
// web page waits in, and the extension's screen. No recipe code, SwiftData or art: the app reads
// the page, so the extension stays small.
let package = Package(
  name: "ShareInboxKit",
  platforms: [.iOS(.v26)],
  products: [.library(name: "ShareInboxKit", targets: ["ShareInboxKit"])],
  targets: [.target(name: "ShareInboxKit")]
)
