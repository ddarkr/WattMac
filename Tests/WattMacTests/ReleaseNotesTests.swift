import XCTest

@testable import WattMac

final class ReleaseNotesTests: XCTestCase {
    func testPreviewLimitsChangesWithoutLosingInstallationDetails() throws {
        let notes = ReleaseNotes("""
        WattMac 1.1 improves power monitoring.

        - **Charging** now shows the limit.
        - Faster sampling.
        - Japanese translations.

        ### Installation
        Download [WattMac.dmg](https://example.com/WattMac.dmg).

        SHA-256: `abc123`

        **Full changelog**: <https://example.com/compare>
        """)

        XCTAssertEqual(notes.preview.map(\.kind), [.paragraph, .bullet, .bullet])
        XCTAssertEqual(notes.blocks.dropFirst(notes.preview.count).map(\.kind), [
            .bullet, .heading, .paragraph, .paragraph, .paragraph
        ])
        XCTAssertEqual(notes.blocks.map { String($0.text.characters) }, [
            "WattMac 1.1 improves power monitoring.", "Charging now shows the limit.", "Faster sampling.",
            "Japanese translations.", "Installation", "Download WattMac.dmg.", "SHA-256: abc123",
            "Full changelog: https://example.com/compare"
        ])
        let change = try XCTUnwrap(notes.blocks.first { $0.kind == .bullet })
        XCTAssertEqual(change.text.runs.first?.inlinePresentationIntent, .stronglyEmphasized)
        let checksum = try XCTUnwrap(notes.blocks.first { $0.text.characters.starts(with: "SHA-256") })
        XCTAssertEqual(checksum.text.runs.last?.inlinePresentationIntent, .code)
    }

    func testPreviewIncludesInitialHeadingAndStopsAtNextSection() {
        let notes = ReleaseNotes("## 변경 사항\n\n1. 첫째\n2. 둘째\n\n### 설치\n\n앱을 옮기세요.")
        XCTAssertEqual(notes.preview.map(\.kind), [.heading, .number(1), .number(2)])
        XCTAssertEqual(notes.blocks.last.map { String($0.text.characters) }, "앱을 옮기세요.")
    }

    func testLinksAndImagesKeepLabelsWithoutActionableURLs() throws {
        let notes = ReleaseNotes("[Guide](file:///tmp/guide) ![Chart](https://example.com/chart.png)")
        let block = try XCTUnwrap(notes.blocks.first)
        XCTAssertEqual(String(block.text.characters), "Guide Chart")
        for run in block.text.runs {
            XCTAssertNil(run.link)
            XCTAssertNil(run.imageURL)
        }
    }

    func testEmptyAndPlainTextNotes() {
        XCTAssertTrue(ReleaseNotes(" \n\t\r\n").blocks.isEmpty)
        let notes = ReleaseNotes("\n  충전 상태 표시 개선  \n")
        XCTAssertEqual(notes.preview.map(\.kind), [.paragraph])
        XCTAssertEqual(notes.blocks.first.map { String($0.text.characters) }, "충전 상태 표시 개선")
    }

    func testThematicBreaksDoNotBecomePreviewOrBodyText() {
        XCTAssertTrue(ReleaseNotes("---").blocks.isEmpty)
        let notes = ReleaseNotes("Faster sampling.\n\n---\n\n### Installation\n\nOpen WattMac.dmg.")
        XCTAssertEqual(notes.preview.map(\.kind), [.paragraph])
        XCTAssertEqual(notes.blocks.map { String($0.text.characters) }, [
            "Faster sampling.", "Installation", "Open WattMac.dmg."
        ])
    }
}
