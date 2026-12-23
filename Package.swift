// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CursorRing",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "CursorRing", targets: ["CursorRing"])],
    targets: [
        .target(name: "CursorRingCore"),
        .executableTarget(name: "CursorRing", dependencies: ["CursorRingCore"]),
        .testTarget(name: "CursorRingCoreTests", dependencies: ["CursorRingCore"])
    ]
)
