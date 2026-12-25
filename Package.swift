// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WattMac",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "WattMac", plugins: [.plugin(name: "CompileCatalog")]),
        .testTarget(name: "WattMacTests", dependencies: ["WattMac"]),
        .plugin(name: "CompileCatalog", capability: .buildTool())
    ]
)
