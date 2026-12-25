import Foundation

enum Period: String, CaseIterable, Identifiable, Sendable {
    case five, fifteen, thirty, hour, day, week, month

    var id: String { rawValue }
    func start(at now: Date) -> Date {
        let component: Calendar.Component
        switch self {
        case .five: return now.addingTimeInterval(-5 * 60)
        case .fifteen: return now.addingTimeInterval(-15 * 60)
        case .thirty: return now.addingTimeInterval(-30 * 60)
        case .hour: return now.addingTimeInterval(-3600)
        case .day: component = .day
        case .week: component = .weekOfYear
        case .month: component = .month
        }
        return Calendar.current.date(byAdding: component, value: -1, to: now) ?? now
    }

    func displayPoints(_ points: [PowerPoint]) -> [PowerPoint] {
        let width: TimeInterval
        switch self {
        case .five: width = 2
        case .fifteen: width = 5
        case .thirty: width = 10
        case .hour: width = 20
        case .day, .week, .month: return points // History already reduces calendar ranges.
        }

        // Keep the last real reading per segment and fixed time bucket as the window slides.
        var result: [PowerPoint] = []
        result.reserveCapacity(min(points.count, 181))
        var bucketEnd = Date.distantPast
        for point in points {
            if point.date >= bucketEnd || result.last?.segment != point.segment {
                let bucket = floor(point.date.timeIntervalSinceReferenceDate / width)
                bucketEnd = Date(timeIntervalSinceReferenceDate: (bucket + 1) * width)
                result.append(point)
            } else {
                result[result.count - 1] = point
            }
        }
        return result
    }
}
