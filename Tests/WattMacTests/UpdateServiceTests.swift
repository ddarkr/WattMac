import CryptoKit
import XCTest

@testable import WattMac

final class UpdateServiceTests: XCTestCase {
    private let base = "https://github.com/ddarkr/WattMac/releases/download/v1.10/"
    private let archiveName = "WattMac-1.10-arm64.zip"

    private func metadata(
        tag: String = "v1.10",
        draft: Bool = false,
        prerelease: Bool = false,
        assets: [[String: String]]? = nil
    ) throws -> Data {
        try JSONSerialization.data(withJSONObject: [
            "tag_name": tag,
            "body": "## Changes\n- Faster sampling",
            "draft": draft,
            "prerelease": prerelease,
            "assets": assets ?? [asset(archiveName), asset(archiveName + ".sig")]
        ] as [String: Any])
    }

    private func asset(_ filename: String, url: String? = nil) -> [String: String] {
        ["name": filename, "browser_download_url": url ?? base + filename]
    }

    func testNewerStableReleasePreservesNotesAndSelectsBothAssets() throws {
        let data = try metadata(assets: [asset(archiveName + ".sig"), asset("WattMac.dmg"), asset(archiveName)])
        let release = try XCTUnwrap(UpdateService.parse(data, currentVersion: "1.9.99"))
        XCTAssertEqual(release.version, "1.10")
        XCTAssertEqual(release.notes, "## Changes\n- Faster sampling")
        XCTAssertEqual(release.archiveURL.absoluteString, base + archiveName)
        XCTAssertEqual(release.signatureURL.absoluteString, base + archiveName + ".sig")
    }

    func testCurrentOlderDraftAndPrereleaseDoNotRequireSignedAssets() throws {
        let data = try metadata(assets: [])
        for current in ["1.10", "1.10.0", "1.10.1", "2.0"] {
            XCTAssertNil(try UpdateService.parse(data, currentVersion: current))
        }
        XCTAssertNil(try UpdateService.parse(metadata(tag: "v1.1.0", assets: []), currentVersion: "1.1"))
        XCTAssertNil(try UpdateService.parse(metadata(draft: true, assets: []), currentVersion: "1.1"))
        XCTAssertNil(try UpdateService.parse(metadata(prerelease: true, assets: []), currentVersion: "1.1"))
    }

    func testInvalidVersionsCannotOfferAnUpdate() throws {
        for tag in ["1.10", "v1..10", "v1.10.", "v1.10-beta", "v1.10/../2", "v+1.10", "v１.10"] {
            XCTAssertThrowsError(try UpdateService.parse(metadata(tag: tag), currentVersion: "1.1"), tag)
        }
        XCTAssertThrowsError(try UpdateService.parse(metadata(), currentVersion: "unknown"))
    }

    func testRequiresExactAssetNamesAndURLs() throws {
        let archive = asset(archiveName)
        let signature = asset(archiveName + ".sig")
        let spoofedBase = base.replacingOccurrences(of: "github.com", with: "github.com.evil")
        let invalidAssets = [
            [archive], [signature],
            [archive, asset("other.sig", url: base + archiveName + ".sig")],
            [archive, asset(archiveName + ".sig", url: base + archiveName)],
            [asset(archiveName, url: "not a URL"), signature],
            [asset(archiveName, url: base + archiveName + "?token=other"), signature],
            [asset(archiveName, url: spoofedBase + archiveName), signature],
            [asset(archiveName, url: base.replacingOccurrences(of: "ddarkr", with: "other") + archiveName), signature],
            [asset(archiveName, url: base.replacingOccurrences(of: "https", with: "http") + archiveName), signature]
        ]
        for assets in invalidAssets {
            XCTAssertThrowsError(try UpdateService.parse(metadata(assets: assets), currentVersion: "1.1"))
        }
    }

    @MainActor
    func testVerifiedDownloadKeepsOnlyTheSignedArchive() async throws {
        let fixture = try DownloadFixture()
        defer { fixture.cleanUp() }
        let release = try XCTUnwrap(UpdateService.parse(metadata(), currentVersion: "1.1"))
        let result = try await fixture.download(release)
        XCTAssertEqual(try Data(contentsOf: result), fixture.content)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fixture.signatureFile.path))
    }

    @MainActor
    func testRejectedDownloadsLeaveNoTemporaryFiles() async throws {
        let release = try XCTUnwrap(UpdateService.parse(metadata(), currentVersion: "1.1"))
        for failure in DownloadFixture.Failure.allCases {
            let fixture = try DownloadFixture()
            defer { fixture.cleanUp() }
            do {
                _ = try await fixture.download(release, failure: failure)
                XCTFail("Accepted \(failure)")
            } catch let error as URLError {
                XCTAssertEqual(error.code, failure == .httpError ? .badServerResponse : .cannotDecodeContentData)
            }
            XCTAssertFalse(FileManager.default.fileExists(atPath: fixture.signatureFile.path))
            XCTAssertFalse(FileManager.default.fileExists(atPath: fixture.archiveFile.path))
        }
    }
}

private struct DownloadFixture {
    enum Failure: CaseIterable {
        case tamperedArchive, badSignature, malformedSignature, httpError
    }

    let content = Data("signed archive bytes".utf8)
    let signatureFile = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let archiveFile = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private let publicKey: String
    private let signature: String

    init() throws {
        let key = try Curve25519.Signing.PrivateKey(rawRepresentation: Data(0 ..< 32))
        publicKey = key.publicKey.rawRepresentation.base64EncodedString()
        signature = try key.signature(for: content).base64EncodedString() + "\n"
    }

    func download(_ release: UpdateRelease, failure: Failure? = nil) async throws -> URL {
        try await UpdateService.download(release, publicKey: publicKey) { url in
            let file: URL
            if url == release.signatureURL {
                file = signatureFile
                switch failure {
                case .badSignature: try Data(repeating: 0, count: 64).base64EncodedData().write(to: file)
                case .malformedSignature: try Data("invalid".utf8).write(to: file)
                default: try Data(signature.utf8).write(to: file)
                }
            } else {
                XCTAssertEqual(url, release.archiveURL)
                file = archiveFile
                let bytes = failure == .tamperedArchive ? content + Data([0]) : content
                try bytes.write(to: file)
            }
            let status = failure == .httpError && file == archiveFile ? 404 : 200
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)
            return try (file, XCTUnwrap(response))
        }
    }

    func cleanUp() {
        try? FileManager.default.removeItem(at: signatureFile)
        try? FileManager.default.removeItem(at: archiveFile)
    }
}
