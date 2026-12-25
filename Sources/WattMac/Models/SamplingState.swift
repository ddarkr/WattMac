struct SamplingState: Equatable {
    var menuInterval: Double
    var dashboard = false
    var popover = false
    var screenOff = false
    var sleeping = false

    var interval: Double? {
        if sleeping { return nil }
        if screenOff { return max(30, menuInterval * 2) }
        if dashboard { return 1 }
        if popover { return 2 }
        return menuInterval
    }

    var includeApps: Bool { dashboard && !screenOff && !sleeping }

    func deadline(after last: ContinuousClock.Instant?, previousInterval: Double?, now: ContinuousClock.Instant)
        -> ContinuousClock.Instant? {
        guard let interval else { return nil }
        guard let last else { return now }
        // Finish the previously advertised interval before slowing down, so it won't look like a gap.
        return max(now, last.advanced(by: .seconds(min(interval, previousInterval ?? interval))))
    }
}
