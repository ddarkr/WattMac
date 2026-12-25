import XCTest

@testable import WattMac

@MainActor
final class HistoryTests: XCTestCase {
    private func location() -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        addTeardownBlock { try FileManager.default.removeItem(at: folder) }
        return folder.appending(path: "history.sqlite")
    }

    func testWeightedPowerExcludesMissingSamplesAndUnmeasuredTime() throws {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        func point(_ seconds: Double, _ watts: Double, segment: Int = 0) -> PowerPoint {
            PowerPoint(date: start.addingTimeInterval(seconds), watts: watts, segment: segment)
        }
        let stats = PowerStats(points: [
            point(0, 10), point(1, 30), point(4, 30), point(5, .nan), point(6, 100),
            point(500, 5, segment: 1), point(501, 5, segment: 1)
        ])
        XCTAssertEqual(stats.peak, 100)
        XCTAssertEqual(stats.average, 23)
        XCTAssertEqual(try XCTUnwrap(stats.wattHours), 115.0 / 3600, accuracy: 1e-10)
        XCTAssertNil(PowerStats(points: []).average)
        XCTAssertNil(PowerStats(points: [point(0, 10)]).wattHours)
    }

    func testGapsSurviveReopeningAndCannotAccumulateEnergy() async throws {
        let url = location()
        let start = Date()
        let history = try History(url: url)
        let samples: [(Double, Double?)] = [
            (0, 10), (5, 20), (6, nil), (7, 30), (80, 40), (85, 0), (86, -1), (87, 60)
        ]
        for (seconds, watts) in samples {
            try await history.record(
                Reading(date: start.addingTimeInterval(seconds), system: watts), interval: 5, retentionDays: 7
            )
        }
        let reopened = try History(url: url)
        let end = start.addingTimeInterval(87)
        let points = try await reopened.points(since: start, until: end)
        XCTAssertEqual(points.map(\.watts), [10, 20, 30, 40, 0, 60])
        XCTAssertEqual(Set(points.map(\.segment)).count, 4)
        let stats = try await reopened.stats(since: start, until: end)
        XCTAssertEqual(stats.average, 17.5)
        XCTAssertEqual(try XCTUnwrap(stats.wattHours), 175.0 / 3600, accuracy: 1e-10)
    }

    func testWindowClipsIntervalsWithoutPlottingOutsideSamples() async throws {
        let history = try History(url: location())
        let start = Date()
        for seconds in [0.0, 10, 20] {
            try await history.record(
                Reading(date: start.addingTimeInterval(seconds), system: seconds), interval: 10, retentionDays: 1
            )
        }
        let since = start.addingTimeInterval(5)
        let until = start.addingTimeInterval(15)
        let points = try await history.points(since: since, until: until)
        XCTAssertEqual(points.map(\.watts), [10])
        let stats = try await history.stats(since: since, until: until)
        XCTAssertEqual(stats.peak, 15)
        XCTAssertEqual(stats.average, 10)
        XCTAssertEqual(try XCTUnwrap(stats.wattHours), 100.0 / 3600, accuracy: 1e-10)
    }

    func testCalendarChartKeepsPeakButStatsUseEveryReading() async throws {
        let history = try History(url: location())
        let start = Date()
        let since = start.addingTimeInterval(-20 * 86400)
        for (index, watts) in [10.0, 20, 90, 40, 10].enumerated() {
            let date = start.addingTimeInterval(Double(index))
            try await history.record(Reading(date: date, system: watts), interval: 1, retentionDays: 30)
            if index == 2 {
                let partial = try await history.stats(since: since, until: date)
                XCTAssertEqual(partial.average, 35)
            }
        }
        let end = start.addingTimeInterval(4)
        let points = try await history.points(since: since, until: end)
        XCTAssertLessThan(points.count, 5)
        XCTAssertEqual(points.map(\.watts).max(), 90)
        let stats = try await history.stats(since: since, until: end)
        XCTAssertEqual(stats.average, 40)
        XCTAssertEqual(try XCTUnwrap(stats.wattHours), 160.0 / 3600, accuracy: 1e-10)
    }

    func testRetentionExportAndClearInvalidateCachedWindows() async throws {
        let url = location()
        let history = try History(url: url)
        let csv = url.deletingLastPathComponent().appending(path: "export.csv")
        let now = Date()
        let old = now.addingTimeInterval(-2 * 86400)
        try await history.record(Reading(date: old, system: 90), interval: 5, retentionDays: 30)
        try await history.record(
            Reading(date: now.addingTimeInterval(-1), system: 12, battery: -12), interval: 5, retentionDays: 30
        )
        try await history.record(Reading(date: now, input: 10), interval: 5, retentionDays: 30)
        let before = try await history.stats(since: old, until: now)
        XCTAssertEqual(before.peak, 90)
        try await history.prune(retentionDays: 1)
        let after = try await history.stats(since: old, until: now)
        XCTAssertEqual(after.peak, 12)
        try await history.export(to: csv)
        let lines = try String(contentsOf: csv, encoding: .utf8).split(whereSeparator: \.isNewline)
        XCTAssertEqual(lines.count, 3)
        XCTAssertTrue(lines.contains { $0.hasSuffix(",12.0,,-12.0,1,0,0") })
        XCTAssertTrue(lines.contains { $0.hasSuffix(",,10.0,,1,0,0") })
        try await history.clear()
        let cleared = try await history.points(since: old, until: now)
        XCTAssertTrue(cleared.isEmpty)
        try await history.export(to: csv)
        let empty = try String(contentsOf: csv, encoding: .utf8)
        XCTAssertEqual(empty.split(whereSeparator: \.isNewline).count, 1)
    }
}
