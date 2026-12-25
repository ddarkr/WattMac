import XCTest

@testable import WattMac

private struct Catalog: Decodable {
    struct Entry: Decodable {
        let localizations: [String: Translation]
    }

    struct Translation: Decodable {
        let stringUnit: Unit
    }

    struct Unit: Decodable {
        let state: String
        let value: String
    }

    let sourceLanguage: String
    let strings: [String: Entry]
}

final class LocalizationTests: XCTestCase {
    private func catalog() throws -> Catalog {
        let url = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../Resources/Localizable.xcstrings")
        return try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: url))
    }

    func testCatalogHasCompleteTranslationsWithMatchingArguments() throws {
        let catalog = try catalog()
        XCTAssertEqual(catalog.sourceLanguage, "ko")
        XCTAssertFalse(catalog.strings.isEmpty)
        for (key, entry) in catalog.strings {
            let expected = signature(key)
            for language in ["ko", "en", "ja"] {
                let context = "\(language): \(key)"
                let unit = try XCTUnwrap(entry.localizations[language]?.stringUnit, context)
                XCTAssertEqual(unit.state, "translated", context)
                XCTAssertFalse(unit.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, context)
                if language == "ko" {
                    XCTAssertEqual(unit.value, key, context)
                } else {
                    XCTAssertFalse(unit.value.contains(/[가-힣]/), context)
                }
                XCTAssertEqual(signature(unit.value), expected, context)
            }
        }
    }

    private func signature(_ format: String) -> [String] {
        var next = 1
        let matches = format.matches(of: /%%|%(?:([0-9]+)\$)?(lld|@)|[%％]/)
        let interpolated = matches.contains { $0.2 != nil }
        return matches.map { match in
            guard let type = match.2 else {
                return interpolated && match.0 == "%" ? "unescaped %" : "%"
            }
            let position = match.1.map(String.init) ?? String(next)
            next += 1
            return "\(position):\(type)"
        }.sorted()
    }

    func testLocalizedChargeLimitInEachLanguage() throws {
        let catalog = try catalog()
        let limit = 85
        let entry = try XCTUnwrap(catalog.strings["%lld%%까지 충전 중"])
        for language in ["ko", "en", "ja"] {
            let url = try XCTUnwrap(Bundle.wattMac.url(forResource: language, withExtension: "lproj"))
            let bundle = try XCTUnwrap(Bundle(url: url))
            let text = String(localized: "\(limit)%까지 충전 중", bundle: bundle, locale: Locale(identifier: language))
            let format = try XCTUnwrap(entry.localizations[language]?.stringUnit.value)
            let expected = format.replacing(/%(?:1\$)?lld/, with: String(limit)).replacing("%%", with: "%")
            XCTAssertEqual(text, expected, language)
        }
    }

    func testRegionalLanguageMatchingAndEnglishFallback() throws {
        guard #available(macOS 15.4, *) else { throw XCTSkip("Explicit bundle language lookup requires macOS 15.4") }
        let key = "충전 중"
        let entry = try XCTUnwrap(catalog().strings[key])
        for (region, language) in [("ko-KR", "ko"), ("ja-JP", "ja"), ("en-GB", "en"), ("fr-CA", "en")] {
            let text = Bundle.wattMac.localizedString(
                forKey: key, value: nil, table: nil, localizations: [Locale.Language(identifier: region)]
            )
            XCTAssertEqual(text, entry.localizations[language]?.stringUnit.value, region)
        }
    }
}
