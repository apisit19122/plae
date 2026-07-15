// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Plae",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "PlaeKit"),
        .executableTarget(name: "Plae", dependencies: ["PlaeKit"]),
        .testTarget(name: "PlaeTests", dependencies: ["PlaeKit"]),
    ]
)
