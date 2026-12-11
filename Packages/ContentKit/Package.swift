// swift-tools-version: 6.2
import PackageDescription

// Shared by the app and tools/build-content: the manifest's types, and loading Content.bundle.
// Ships in the app, so it has no dependencies beyond Foundation (docs/SPEC.md §5).
let package = Package(
    name: "ContentKit",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "ContentKit", targets: ["ContentKit"]),
    ],
    targets: [
        .target(name: "ContentKit"),
        .testTarget(name: "ContentKitTests", dependencies: ["ContentKit"]),
    ],
    swiftLanguageModes: [.v6]
)
