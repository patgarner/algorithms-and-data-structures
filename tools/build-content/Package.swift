// swift-tools-version: 6.2
import PackageDescription

// Build-time only: nothing here ships in the app, so third-party dependencies
// (Yams) are allowed. See docs/SPEC.md §6.
let package = Package(
    name: "build-content",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "build-content", targets: ["build-content"]),
        .library(name: "ContentCatalog", targets: ["ContentCatalog"]),
    ],
    dependencies: [
        .package(path: "../../Packages/ContentKit"),
        .package(url: "https://github.com/swiftlang/swift-markdown.git", from: "0.9.0"),
        .package(url: "https://github.com/jpsim/Yams.git", from: "6.3.0"),
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.8.2"),
    ],
    targets: [
        .target(
            name: "ContentCatalog",
            dependencies: [
                .product(name: "ContentKit", package: "ContentKit"),
                .product(name: "Markdown", package: "swift-markdown"),
                .product(name: "Yams", package: "Yams"),
            ]
        ),
        .executableTarget(
            name: "build-content",
            dependencies: [
                "ContentCatalog",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ]
        ),
        .testTarget(
            name: "ContentCatalogTests",
            dependencies: ["ContentCatalog"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
