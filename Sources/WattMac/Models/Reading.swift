import Foundation

struct Reading: Sendable {
    var date = Date()
    var connected: Bool?
    var isCharging, fullyCharged: Bool?
    // Watts at the Mac. Positive battery power means charging.
    var system, input, battery: Double?
    var estimatedSystem = false
    var estimatedInput = false
    var cpu, gpu, ane, memory, display, usb: Double?
    var dcs, packageWatts: Double?
    var percent, temperature, ratedWatts, inputVolts, inputAmps: Double?
    var cycles, designMAh, fullMAh, remainingMAh, minutesToFull, minutesToEmpty: Int?
    var apps: [AppLoad] = []
}

extension Reading {
    // IOReport covers the interval between samples. Approximate the matching SMC
    // mean only when both endpoints describe the same sources and battery mode.
    func intervalReading(since previous: Reading?, interval: Double) -> Reading {
        guard let previous, cpu != nil, connected != nil, connected == previous.connected,
              date > previous.date, date.timeIntervalSince(previous.date) <= interval * 2,
              estimatedSystem == previous.estimatedSystem, estimatedInput == previous.estimatedInput,
              (system == nil) == (previous.system == nil), (input == nil) == (previous.input == nil),
              let oldBattery = previous.battery, let battery, oldBattery * battery > 0 || oldBattery == battery
        else { return self }
        func mean(_ old: Double?, _ current: Double?) -> Double? {
            guard let old, let current else { return current }
            return (old + current) / 2
        }
        var result = self
        result.system = mean(previous.system, system)
        result.display = mean(previous.display, display)
        result.usb = mean(previous.usb, usb)
        result.battery = (oldBattery + battery) / 2
        result.input = mean(previous.input, input)
        return result
    }
}

struct AppLoad: Sendable {
    let name: String
    let cpuPercent: Double
}

struct PowerPoint: Sendable {
    let date: Date
    let watts: Double
    let segment: Int
}
