// swift-tools-version: 6.2
import Foundation
import PackageDescription

// Trial for #218: the plate renderer as a WebAssembly module. See README.md.
let variant = ProcessInfo.processInfo.environment["PLATE_VARIANT"] ?? "embedded"
let profiling = ProcessInfo.processInfo.environment["PLATE_PROFILE"] != nil
let defines = ["full": "FULL", "core": "BARE", "embedded": "BARE"]
let package = Package(
  name: "PlateWasm",
  targets: [
    .executableTarget(
      name: "PlateWasm",
      swiftSettings: [
        .unsafeFlags(["-Osize", "-wmo", "-Xclang-linker", "-mexec-model=reactor"])
      ] + (defines[variant].map { [.define($0)] } ?? [])
        + (profiling ? [.define("PROFILE")] : []),
      linkerSettings: [
        .unsafeFlags(
          [
            "-Xclang-linker", "-mexec-model=reactor", "-Xlinker", "--gc-sections",
          ] + (profiling ? [] : ["-Xlinker", "-s"])
            + (variant == "embedded" ? ["-Xlinker", "-lswiftUnicodeDataTables"] : []))
      ])
  ]
)
