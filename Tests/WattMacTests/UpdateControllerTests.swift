import XCTest

@testable import WattMac

final class UpdateControllerTests: XCTestCase {
    private let key = Data(repeating: 7, count: 32).base64EncodedString()
    private let release = UpdateRelease(
        version: "1.2", notes: "Release notes",
        archiveURL: URL(filePath: "/WattMac-1.2-arm64.zip"),
        signatureURL: URL(filePath: "/WattMac-1.2-arm64.zip.sig")
    )

    private func isolatedDefaults() throws -> UserDefaults {
        let suite = UUID().uuidString
        addTeardownBlock { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        return try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    @MainActor
    func testDailyCheckSurvivesRelaunchAndManualCheckBypassesDelay() async throws {
        let defaults = try isolatedDefaults()
        var checks = 0
        var now = Date(timeIntervalSince1970: 100000)
        func launch() -> UpdateController {
            let controller = UpdateController(
                defaults: defaults, currentVersion: "1.1", publicKey: key,
                actions: .init(now: { now }, latest: { _ in
                    checks += 1
                    return nil
                })
            )
            controller.start()
            return controller
        }
        let first = launch()
        first.start()
        first.check()
        await first.operation?.value
        XCTAssertEqual(first.status, .current)
        XCTAssertEqual(checks, 1)
        now.addTimeInterval(86000)
        XCTAssertEqual(launch().status, .idle)
        now.addTimeInterval(400)
        let due = launch()
        await due.operation?.value
        XCTAssertEqual(checks, 2)
        due.check()
        await due.operation?.value
        XCTAssertEqual(checks, 3)
    }

    @MainActor
    func testManualCheckNeverAutoInstallsAndDisabledChecksPersist() async throws {
        let defaults = try isolatedDefaults()
        let original = UpdateController(defaults: defaults, currentVersion: "1.1", publicKey: key)
        XCTAssertTrue(original.automaticallyChecks)
        XCTAssertFalse(original.automaticallyInstalls)
        original.automaticallyChecks = false
        original.automaticallyInstalls = true
        var downloads = 0
        let controller = UpdateController(
            defaults: defaults, currentVersion: "1.1", publicKey: key,
            actions: .init(latest: { [release] _ in release }, download: { _, _ in
                downloads += 1
                throw URLError(.badServerResponse)
            })
        )
        controller.start()
        XCTAssertNil(controller.operation)
        XCTAssertTrue(controller.automaticallyInstalls)
        controller.check()
        await controller.operation?.value
        XCTAssertEqual(controller.release, release)
        XCTAssertEqual(downloads, 0)
        controller.install()
        controller.install()
        controller.check()
        await controller.operation?.value
        XCTAssertEqual(downloads, 1)
        XCTAssertEqual(controller.status, .installFailed)
        XCTAssertEqual(controller.release, release)
    }

    @MainActor
    func testMissingOrMalformedKeyStillAllowsManualDiscovery() async throws {
        for invalid in [nil, "not-a-key", "YQ=="] {
            let controller = UpdateController(
                defaults: try isolatedDefaults(), currentVersion: "1.1", publicKey: invalid,
                actions: .init(latest: { [release] _ in release }, download: { _, _ in
                    XCTFail("An untrusted build must not download an update")
                    throw URLError(.cancelled)
                })
            )
            controller.check()
            await controller.operation?.value
            XCTAssertFalse(controller.canInstall)
            XCTAssertEqual(controller.release, release)
            controller.install()
            XCTAssertNil(controller.operation)
        }
    }

    @MainActor
    func testDisablingEitherPreferenceDuringAutomaticDownloadDiscardsArchive() async throws {
        for disableChecks in [true, false] {
            let archive = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: archive) }
            @MainActor final class ActiveController {
                weak var controller: UpdateController?
            }
            let active = ActiveController()
            let controller = UpdateController(
                defaults: try isolatedDefaults(), currentVersion: "1.1", publicKey: key,
                actions: .init(latest: { [release] _ in release }, download: { _, _ in
                    try Data([1]).write(to: archive)
                    if disableChecks {
                        active.controller?.automaticallyChecks = false
                    } else {
                        active.controller?.automaticallyInstalls = false
                    }
                    return archive
                }, prepare: { _, _ in
                    XCTFail("Cancelled automatic download reached staging")
                    throw URLError(.cancelled)
                })
            )
            active.controller = controller
            controller.automaticallyInstalls = true
            controller.start()
            await controller.operation?.value
            XCTAssertEqual(controller.release, release)
            XCTAssertEqual(controller.status, .idle)
            XCTAssertFalse(controller.automaticallyChecks && controller.automaticallyInstalls)
            XCTAssertFalse(FileManager.default.fileExists(atPath: archive.path))
        }
    }

    @MainActor
    func testRelaunchFailureRemovesArchiveAndStagingDirectory() async throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appending(path: UUID().uuidString)
        let staging = root.appending(path: "staging")
        let archive = root.appending(path: "update.zip")
        try files.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }
        try Data([1]).write(to: archive)
        var attempted = false
        let controller = UpdateController(
            defaults: try isolatedDefaults(), currentVersion: "1.1", publicKey: key,
            actions: .init(latest: { [release] _ in release }, download: { _, _ in archive }, prepare: { _, _ in
                staging.appending(path: "WattMac.app")
            }, relaunch: { _ in
                attempted = true
                XCTAssertFalse(files.fileExists(atPath: archive.path))
                throw URLError(.cannotOpenFile)
            })
        )
        controller.automaticallyInstalls = true
        controller.start()
        await controller.operation?.value
        XCTAssertTrue(attempted)
        XCTAssertEqual(controller.status, .installFailed)
        XCTAssertFalse(files.fileExists(atPath: staging.path))
    }

    @MainActor
    func testRollbackStopsAutomaticReinstallationAcrossLaunches() throws {
        let defaults = try isolatedDefaults()
        let initial = UpdateController(defaults: defaults, currentVersion: "1.1", publicKey: key)
        initial.automaticallyInstalls = true
        let restored = UpdateController(defaults: defaults, currentVersion: "1.1", publicKey: key, didRollBack: true)
        restored.start()
        XCTAssertEqual(restored.status, .rolledBack)
        XCTAssertNil(restored.operation)
        let next = UpdateController(defaults: defaults, currentVersion: "1.1", publicKey: key)
        XCTAssertTrue(next.automaticallyChecks)
        XCTAssertFalse(next.automaticallyInstalls)
    }

    @MainActor
    func testManualRetryAfterCheckFailure() async throws {
        var offline = true
        let controller = UpdateController(
            defaults: try isolatedDefaults(), currentVersion: "1.1", publicKey: key,
            actions: .init(latest: { _ in
                if offline {
                    offline = false
                    throw URLError(.notConnectedToInternet)
                }
                return nil
            })
        )
        controller.start()
        await controller.operation?.value
        XCTAssertEqual(controller.status, .checkFailed)
        controller.check()
        await controller.operation?.value
        XCTAssertEqual(controller.status, .current)
    }
}
