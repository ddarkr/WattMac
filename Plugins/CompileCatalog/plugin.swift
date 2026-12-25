import Foundation
import PackagePlugin

@main
struct CompileCatalog: BuildToolPlugin {
    func createBuildCommands(context: PluginContext, target _: Target) async throws -> [Command] {
        let catalog = context.package.directoryURL.appendingPathComponent("Resources/Localizable.xcstrings")
        let output = context.pluginWorkDirectoryURL
        return [
            .buildCommand(
                displayName: "Compile Localizable.xcstrings",
                executable: URL(fileURLWithPath: "/usr/bin/xcrun"),
                arguments: ["xcstringstool", "compile", "--output-directory", output.path, catalog.path],
                inputFiles: [catalog],
                outputFiles: ["ko", "en", "ja"].map { output.appendingPathComponent("\($0).lproj") }
            )
        ]
    }
}
