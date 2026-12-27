import XCTest

@testable import WattMac

final class UpdateInstallerTests: XCTestCase {
    private let root = URL(fileURLWithPath: "/private/tmp", isDirectory: true)
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
    private var current: URL { root.appendingPathComponent("Installed.app", isDirectory: true) }
    private var candidate: URL { root.appendingPathComponent("WattMac.app", isDirectory: true) }
    private var archive: URL { root.appendingPathComponent("WattMac-1.2-arm64.zip") }
    private let files = FileManager.default

    override func setUpWithError() throws {
        try super.setUpWithError()
        try files.createDirectory(at: root, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        try files.createDirectory(at: current.appendingPathComponent("Contents"), withIntermediateDirectories: true)
        try writeInfo(current, changes: ["CFBundleVersion": "2", "CFBundleShortVersionString": "1.1"])
        let binary = candidate.appendingPathComponent("Contents/MacOS/WattMac")
        try files.createDirectory(at: binary.deletingLastPathComponent(), withIntermediateDirectories: true)
        try files.copyItem(at: URL(fileURLWithPath: "/bin/echo"), to: binary)
        let resource = candidate.appendingPathComponent("Contents/Resources/license.txt")
        try files.createDirectory(at: resource.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("original".utf8).write(to: resource)
        try writeInfo(candidate)
    }

    override func tearDownWithError() throws {
        try files.removeItem(at: root)
        try super.tearDownWithError()
    }

    func testSignedBundleStagedPrivatelyWithoutReplacingInstalledApp() throws {
        try sign()
        try pack()
        let staged = try prepare()
        let directory = staged.deletingLastPathComponent()
        XCTAssertEqual(staged.lastPathComponent, "WattMac.app")
        XCTAssertEqual(directory.deletingLastPathComponent().path, root.path)
        XCTAssertTrue(directory.lastPathComponent.hasPrefix(".WattMac-update-"))
        XCTAssertEqual(try files.attributesOfItem(atPath: directory.path)[.posixPermissions] as? Int, 0o700)
        XCTAssertTrue(files.fileExists(atPath: staged.appendingPathComponent("Contents/MacOS/WattMac").path))
        XCTAssertTrue(files.fileExists(atPath: current.appendingPathComponent("Contents/Info.plist").path))
    }

    func testBuildAndKeyReadFromDiskOnEveryAttempt() throws {
        try sign()
        try pack()
        try files.removeItem(at: try prepare().deletingLastPathComponent())
        try writeInfo(current, changes: ["CFBundleVersion": "3"])
        try assertRejected()
        try writeInfo(current, changes: ["CFBundleVersion": "4"])
        try assertRejected()
        try writeInfo(current, changes: [
            "CFBundleVersion": "2", "WattMacUpdatePublicKey": Data(repeating: 2, count: 32).base64EncodedString()
        ])
        try assertRejected()
    }

    func testSignedButIncompatibleMetadataRejected() throws {
        for change in [
            ["CFBundleIdentifier": "app.doda.Other"], ["CFBundleShortVersionString": "1.3"],
            ["LSMinimumSystemVersion": "999.1"], ["LSMinimumSystemVersion": "14..0"]
        ] {
            try writeInfo(candidate, changes: change)
            try sign()
            try pack()
            try assertRejected()
            try files.removeItem(at: archive)
        }
    }

    func testTamperedSealedResourceRejected() throws {
        try sign()
        try Data("changed".utf8).write(to: candidate.appendingPathComponent("Contents/Resources/license.txt"))
        try pack()
        try assertRejected()
    }

    func testBundleLinkCannotSubstituteSignedAppOutsideStage() throws {
        try sign()
        let target = root.appendingPathComponent("External.app", isDirectory: true)
        try files.moveItem(at: candidate, to: target)
        try files.createSymbolicLink(at: candidate, withDestinationURL: target)
        // Explicitly archive the link itself, not the directory it points at.
        try runTool("/usr/bin/zip", ["-q", "-y", archive.path, "WattMac.app"])
        try assertRejected()
        XCTAssertTrue(files.fileExists(atPath: target.appendingPathComponent("Contents/MacOS/WattMac").path))
    }

    private func assertRejected(file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertThrowsError(try prepare(), file: file, line: line)
        let entries = try files.contentsOfDirectory(atPath: root.path)
        XCTAssertFalse(entries.contains { $0.hasPrefix(".WattMac-update-") }, file: file, line: line)
    }

    private func prepare() throws -> URL {
        let release = UpdateRelease(
            version: "1.2", notes: "", archiveURL: archive, signatureURL: archive.appendingPathExtension("sig")
        )
        return try UpdateInstaller.prepare(archive: archive, release: release, currentApp: current)
    }

    private func writeInfo(_ app: URL, changes: [String: String] = [:]) throws {
        var info = [
            "CFBundleIdentifier": "app.doda.PowerMonitor", "CFBundlePackageType": "APPL",
            "CFBundleExecutable": "WattMac", "CFBundleShortVersionString": "1.2", "CFBundleVersion": "3",
            "LSMinimumSystemVersion": "14.0",
            "WattMacUpdatePublicKey": Data(repeating: 1, count: 32).base64EncodedString()
        ]
        info.merge(changes) { _, new in new }
        let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try data.write(to: app.appendingPathComponent("Contents/Info.plist"))
    }

    private func sign() throws {
        try runTool("/usr/bin/codesign", ["--force", "--options", "runtime", "--sign", "-", candidate.path])
    }

    private func pack() throws {
        try runTool("/usr/bin/ditto", ["-c", "-k", "--keepParent", candidate.path, archive.path])
    }

    private func runTool(_ path: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.currentDirectoryURL = root
        process.arguments = arguments
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw CocoaError(.executableLoad) }
    }
}
