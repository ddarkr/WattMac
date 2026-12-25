import XCTest

@testable import WattMac

final class ChartTests: XCTestCase {
    func testFifteenMinuteChartKeepsStableBucketsAndSegmentBreaks() {
        func point(_ seconds: Double, segment: Int = 1) -> PowerPoint {
            PowerPoint(date: Date(timeIntervalSinceReferenceDate: seconds), watts: seconds + 10, segment: segment)
        }
        let samples = [
            point(3), point(8), point(9), point(10), point(11), point(12),
            point(13, segment: 2), point(14, segment: 2), point(80, segment: 3), point(81, segment: 3)
        ]
        let displayed = Period.fifteen.displayPoints(samples)
        XCTAssertEqual(displayed.map(\.date.timeIntervalSinceReferenceDate), [3, 9, 12, 14, 81])
        XCTAssertEqual(displayed.map(\.segment), [1, 1, 1, 2, 3])
        XCTAssertEqual(displayed.map(\.watts), [13, 19, 22, 24, 91])
    }
}
