// swift-tools-version:5.10
// The game engine and pixel art as a plain Swift package, so both can be tested
// without Xcode: `swift test`, or `swift run ArtPreview out/`.
import PackageDescription

let package = Package(
    name: "EmbersteadCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "EmbersteadCore", targets: ["EmbersteadCore"])],
    targets: [
        .target(name: "EmbersteadCore", path: "Core"),
        .executableTarget(name: "ArtPreview", dependencies: ["EmbersteadCore"], path: "Tools/ArtPreview"),
        .testTarget(name: "CoreTests", dependencies: ["EmbersteadCore"], path: "Tests/CoreTests"),
    ]
)
