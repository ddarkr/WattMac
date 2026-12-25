import Foundation

struct PowerStats: Sendable {
    let average: Double?
    let peak: Double?
    let wattHours: Double?

    init(points: [PowerPoint]) {
        var totals = Totals()
        for point in points {
            totals.add(point)
        }
        self.init(totals)
    }

    init(_ totals: Totals) {
        peak = totals.peak
        if totals.seconds > 0 {
            average = totals.wattSeconds / totals.seconds
            wattHours = totals.wattSeconds / 3600
        } else {
            average = totals.count > 0 ? totals.sum / Double(totals.count) : nil
            wattHours = nil
        }
    }

    struct Totals {
        fileprivate var seconds = 0.0
        fileprivate var wattSeconds = 0.0
        fileprivate var peak: Double?
        fileprivate var sum = 0.0
        fileprivate var count = 0
        private var previous: PowerPoint?

        // Boundary neighbors can contribute a fraction of a trapezoid, never their
        // out-of-window peaks. No extrapolation before/after a measured interval.
        mutating func add(_ point: PowerPoint, since: Date = .distantPast, until: Date = .distantFuture) {
            guard point.watts.isFinite, point.watts >= 0 else {
                previous = nil
                return
            }
            if point.date >= since, point.date <= until {
                peak = max(peak ?? point.watts, point.watts)
                sum += point.watts
                count += 1
            }
            defer { previous = point }
            guard let last = previous, last.segment == point.segment else { return }
            let start = max(last.date, since)
            let end = min(point.date, until)
            let duration = end.timeIntervalSince(start)
            guard duration > 0 else { return }
            let slope = (point.watts - last.watts) / point.date.timeIntervalSince(last.date)
            let firstWatts = last.watts + slope * start.timeIntervalSince(last.date)
            let lastWatts = point.watts - slope * point.date.timeIntervalSince(end)
            peak = max(peak ?? firstWatts, firstWatts, lastWatts)
            seconds += duration
            wattSeconds += (firstWatts + lastWatts) * 0.5 * duration
        }
    }
}
