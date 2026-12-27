import XCTest

@testable import WattMac

final class UpdateRelaunchTests: XCTestCase {
    private let files = FileManager.default

    private func fixture() throws -> UpdateSwap {
        let root = URL(fileURLWithPath: "/private/tmp", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: root, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        addTeardownBlock { try FileManager.default.removeItem(at: root) }
        let installed = root.appendingPathComponent("My WattMac.app", isDirectory: true)
        let stage = UpdateSwap.directory(for: UUID(), beside: installed)
        let staged = stage.appendingPathComponent("WattMac.app", isDirectory: true)
        try files.createDirectory(at: installed, withIntermediateDirectories: true)
        try files.createDirectory(at: stage, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        try files.createDirectory(at: staged, withIntermediateDirectories: false)
        try Data([1]).write(to: installed.appendingPathComponent("build"))
        try Data([2]).write(to: staged.appendingPathComponent("build"))
        return try UpdateSwap(installed: installed, staged: staged)
    }

    private func build(_ app: URL) throws -> Data {
        try Data(contentsOf: app.appendingPathComponent("build"))
    }

    @MainActor
    func testInstalledAppRecoversPhysicalPathFromAliasedExecutable() async throws {
        let swap = try fixture()
        let macOS = swap.installed.appendingPathComponent("Contents/MacOS", isDirectory: true)
        try files.createDirectory(at: macOS, withIntermediateDirectories: true)
        let executable = macOS.appendingPathComponent("WattMac")
        try Data([1]).write(to: executable)
        let alias = String(executable.path.dropFirst("/private".count))
        let handle = try XCTUnwrap(FileHandle(forReadingAtPath: alias))
        defer { handle.closeFile() }

        let installed = try UpdateRelaunch.installedApp(executable: handle.fileDescriptor)
        XCTAssertEqual(installed.path, swap.installed.path)
        let recovered = try UpdateSwap(installed: installed, staged: swap.staged)
        try recovered.exchange()
        XCTAssertEqual(try build(swap.installed), Data([2]))
    }

    @MainActor
    func testInstalledAppRejectsMalformedExecutableSuffix() async throws {
        let swap = try fixture()
        let directory = swap.installed.appendingPathComponent("Contents/Helpers", isDirectory: true)
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        let executable = directory.appendingPathComponent("WattMac")
        try Data([1]).write(to: executable)
        let handle = try FileHandle(forReadingFrom: executable)
        defer { handle.closeFile() }
        XCTAssertThrowsError(try UpdateRelaunch.installedApp(executable: handle.fileDescriptor))
    }

    func testSuccessfulExchangeKeepsRenamedInstallLocation() throws {
        let swap = try fixture()
        try swap.exchange()
        XCTAssertEqual(try build(swap.installed), Data([2]))
        XCTAssertEqual(try build(swap.staged), Data([1]))
        XCTAssertThrowsError(try swap.exchange())
        try swap.discardStaged(swapped: true)
        XCTAssertFalse(files.fileExists(atPath: swap.staged.deletingLastPathComponent().path))
        XCTAssertEqual(try build(swap.installed), Data([2]))
    }

    func testRollbackOnlyRunsOnceAndDiscardsFailedBuild() throws {
        let swap = try fixture()
        try swap.exchange()
        try swap.exchange(restoring: true)
        XCTAssertEqual(try build(swap.installed), Data([1]))
        XCTAssertEqual(try build(swap.staged), Data([2]))
        XCTAssertThrowsError(try swap.exchange(restoring: true))
        try swap.discardStaged(swapped: false)
        XCTAssertEqual(try build(swap.installed), Data([1]))
        XCTAssertFalse(files.fileExists(atPath: swap.staged.path))
    }

    func testFailedRestorePreservesBackupAndConcurrentReplacement() throws {
        let swap = try fixture()
        try swap.exchange()
        try files.moveItem(at: swap.installed, to: swap.installed.appendingPathExtension("moved"))
        try files.createDirectory(at: swap.installed, withIntermediateDirectories: false)
        try Data([3]).write(to: swap.installed.appendingPathComponent("build"))
        XCTAssertThrowsError(try swap.exchange(restoring: true))
        XCTAssertThrowsError(try swap.discardStaged(swapped: false))
        XCTAssertThrowsError(try swap.discardStaged(swapped: true))
        XCTAssertEqual(try build(swap.staged), Data([1]))
        XCTAssertEqual(try build(swap.installed), Data([3]))
    }

    func testRejectsUnrelatedDirectoryAndSubstitutedStage() throws {
        let swap = try fixture()
        let directory = swap.staged.deletingLastPathComponent()
        let unrelated = swap.installed.deletingLastPathComponent().appendingPathComponent("other")
        try files.moveItem(at: directory, to: unrelated)
        let other = unrelated.appendingPathComponent("WattMac.app")
        XCTAssertThrowsError(try UpdateSwap(installed: swap.installed, staged: other))
        try files.createSymbolicLink(at: directory, withDestinationURL: unrelated)
        XCTAssertThrowsError(try swap.exchange())
        XCTAssertThrowsError(try swap.discardStaged(swapped: false))
        XCTAssertEqual(try build(other), Data([2]))
        XCTAssertEqual(try build(swap.installed), Data([1]))
    }

    func testGroupWritableStageCannotBeHandedOff() throws {
        let swap = try fixture()
        try files.setAttributes([.posixPermissions: 0o770], ofItemAtPath: swap.staged.deletingLastPathComponent().path)
        XCTAssertThrowsError(try UpdateSwap(installed: swap.installed, staged: swap.staged))
        XCTAssertThrowsError(try swap.exchange())
        XCTAssertEqual(try build(swap.installed), Data([1]))
    }
}
