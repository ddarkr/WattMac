// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WattMac",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "WattMac"),
        .testTarget(name: "WattMacTests", dependencies: ["WattMac"])
    ]
)
