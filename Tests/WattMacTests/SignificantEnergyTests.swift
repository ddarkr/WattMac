import XCTest

@testable import WattMac

final class SignificantEnergyTests: XCTestCase {
    func testEmptyReportIsDifferentFromUnavailableOrInconsistentReport() {
        let empty: NSDictionary = [
            "bundle_identifiers": [String](), "responsible_bundle_identifiers": [String](),
            "display_names": [String]()
        ]
        XCTAssertEqual(SignificantEnergyApp.parse(empty) { _ in nil }?.count, 0)
        XCTAssertNil(SignificantEnergyApp.parse(nil) { _ in nil })
        let inconsistent: NSDictionary = [
            "bundle_identifiers": ["org.example.app"], "responsible_bundle_identifiers": [""],
            "display_names": [String]()
        ]
        XCTAssertNil(SignificantEnergyApp.parse(inconsistent) { _ in nil })
    }

    func testPreservesRankAndCombinesHelpersWithoutShowingDaemons() throws {
        let report: NSDictionary = [
            "bundle_identifiers": ["helper", "daemon", "helper2", "editor", "invalid;openTab:CPU"],
            "responsible_bundle_identifiers": ["browser", "", "browser", "missing", ""],
            "display_names": ["브라우저", "서비스", "보조 앱", "", "잘못된 항목"]
        ]
        let apps = try XCTUnwrap(SignificantEnergyApp.parse(report) { id in
            guard id != "missing" else { return nil }
            return URL(fileURLWithPath: id == "daemon" ? "/daemon" : "/\(id).app")
        })
        XCTAssertEqual(apps.map(\.id), ["browser", "editor"])
        XCTAssertEqual(apps.map(\.name), ["브라우저", "editor"])
    }
}
