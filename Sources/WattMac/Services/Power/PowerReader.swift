import Foundation
import IOKit

final class PowerReader {
    private let smc = SMC()
    private var registry = BatteryRegistry()

    func reset() {
        smc.reset()
        registry = BatteryRegistry()
    }

    func read() -> Reading {
        let battery = properties("AppleSmartBattery")
        let pack = properties("AppleSmartBatteryPack")
        return registry.read(battery, pack: pack, live: smc.sample())
    }

    private func properties(_ name: String) -> NSDictionary {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(name))
        guard service != 0 else { return [:] }
        defer { IOObjectRelease(service) }
        var properties: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &properties, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let properties
        else { return [:] }
        return properties.takeRetainedValue() as NSDictionary
    }
}

extension NSDictionary {
    fileprivate func number(_ key: String) -> Int? {
        // IOKit may bridge signed mA and mW as unsigned 32- or 64-bit numbers.
        (self[key] as? NSNumber).map { Int($0.int32Value) }
    }

    fileprivate func milli(_ key: String, in range: ClosedRange<Double>) -> Double? {
        guard let raw = number(key) else { return nil }
        let value = Double(raw) / 1_000
        return range.contains(value) ? value : nil
    }

    fileprivate func group(_ key: String) -> NSDictionary { self[key] as? NSDictionary ?? [:] }
}

// UpdateTime covers the battery service, not individual power rails. A new
// registry snapshot can still contain the previous minute's load sample.
private struct SensorClock {
    private var last: Int?
    private var changed: Date?

    mutating func age(_ count: Int?, updated: Date?, now: Date) -> TimeInterval {
        if count == nil || last == nil {
            changed = updated ?? changed ?? now
        } else if count != last {
            changed = now
        }
        last = count
        guard let changed, changed <= now else { return .infinity }
        return now.timeIntervalSince(changed)
    }
}

struct BatteryRegistry {
    private var systemClock = SensorClock()
    private var inputClock = SensorClock()
    private var batteryClock = SensorClock()
    private var registryClock = SensorClock()

    mutating func read(_ source: NSDictionary, pack: NSDictionary, live: Reading) -> Reading {
        var reading = live
        let data = source.group("BatteryData")
        let cells = pack.group("BatteryData")
        let updated = (source["UpdateTime"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) }
        let age = registryClock.age(nil, updated: updated, now: live.date)
        reading.designMAh = capacity(
            data.number("DesignCapacity") ?? cells.number("DesignCapacity") ?? source.number("DesignCapacity")
        )
        reading.fullMAh = capacity(
            data.number("AppleRawMaxCapacity") ?? source.number("AppleRawMaxCapacity")
                ?? data.number("FullChargeCapacity")
        )
        reading.cycles = source.number("CycleCount").flatMap { (0 ..< 65_535).contains($0) ? $0 : nil }
        if age <= 90 {
            reading.connected = (source["ExternalConnected"] as? NSNumber)?.boolValue
            reading.isCharging = (source["IsCharging"] as? NSNumber)?.boolValue
            reading.fullyCharged = (source["FullyCharged"] as? NSNumber)?.boolValue
            reading.remainingMAh =
                data.number("AppleRawCurrentCapacity") ?? source.number("AppleRawCurrentCapacity")
                    ?? data.number("RemainingCapacity")
            if let remaining = reading.remainingMAh, !(0 ..< 65_535).contains(remaining) {
                reading.remainingMAh = nil
            }
            reading.percent = percent(source, reading: reading)
            if let raw = cells.number("Temperature") ?? source.number("Temperature") ?? data.number("Temperature"),
               raw != 0, (-4_000 ... 10_000).contains(raw) {
                reading.temperature = Double(raw) / 100
            }
            if reading.connected == true {
                let adapter = source.group("AdapterDetails")
                if let rating = adapter.number("Watts"), (1 ... 300).contains(rating) {
                    reading.ratedWatts = Double(rating)
                }
            }
            if reading.usb == nil { reading.usb = usbOutput(source["PowerOutDetails"]) }
        }
        let telemetry = source.group("PowerTelemetryData")
        fillPower(&reading, telemetry: telemetry, updated: updated, source: source, age: age)
        if age <= 90 { fillTimes(&reading, source: source) }
        return reading
    }

    private mutating func fillPower(
        _ reading: inout Reading, telemetry: NSDictionary, updated: Date?, source: NSDictionary, age: TimeInterval
    ) {
        let now = reading.date
        let systemAge = systemClock.age(telemetry.number("SystemLoadAccumulatorCount"), updated: updated, now: now)
        let inputAge = inputClock.age(
            telemetry.number("SystemPowerInAccumulatorCount"), updated: updated, now: now
        )
        let batteryAge = batteryClock.age(
            telemetry.number("BatteryPowerAccumulatorCount"), updated: updated, now: now
        )
        if reading.connected == false {
            reading.input = 0
        } else if inputAge <= 90 {
            if reading.connected == true {
                reading.inputVolts = telemetry.milli("SystemVoltageIn", in: 4 ... 50)
                reading.inputAmps = telemetry.milli("SystemCurrentIn", in: 0 ... 6)
            }
            if inputAge <= 12, (reading.input ?? 0) == 0 {
                reading.input = telemetry.milli("SystemPowerIn", in: 0 ... 300) ?? reading.input
            }
        }
        if reading.battery == nil, batteryAge <= 12 {
            reading.battery = telemetry.milli("BatteryPower", in: -300 ... 300)
        }
        if reading.battery == nil, age <= 12, let volts = source.milli("Voltage", in: 5 ... 25),
           let amps = source.milli("InstantAmperage", in: -30 ... 30) ?? source.milli("Amperage", in: -30 ... 30) {
            reading.battery = volts * amps
        }
        if reading.connected == false, let battery = reading.battery, battery >= 0 { reading.battery = nil }
        if reading.system == nil, systemAge <= 12 {
            reading.system = telemetry.milli("SystemLoad", in: 0.01 ... 400)
        }
        balance(&reading)
    }

    private func balance(_ reading: inout Reading) {
        if reading.input == 0, reading.connected != false, (reading.battery ?? 0) >= 0 { reading.input = nil }
        if reading.system == nil, let input = reading.input, let battery = reading.battery, input > battery {
            reading.system = input - battery
            reading.estimatedSystem = true
        } else if reading.input == nil, reading.connected == true, let system = reading.system,
                  let battery = reading.battery, system + battery > 0 {
            reading.input = system + battery
            reading.estimatedInput = true
        }
    }

    private func capacity(_ value: Int?) -> Int? {
        guard let value, (1 ..< 65_535).contains(value) else { return nil }
        return value
    }

    private func percent(_ source: NSDictionary, reading: Reading) -> Double? {
        if let current = source.number("CurrentCapacity"), current >= 0 {
            let maximum = source.number("MaxCapacity") ?? 100
            if maximum > 0, current <= maximum { return 100 * Double(current) / Double(maximum) }
        }
        guard let current = reading.remainingMAh, let full = reading.fullMAh, current <= full else { return nil }
        return 100 * Double(current) / Double(full)
    }

    private func usbOutput(_ details: Any?) -> Double? {
        if let port = details as? NSDictionary { return port.milli("Watts", in: 0 ... 250) }
        guard let ports = details as? [NSDictionary] else { return nil }
        var sum: Double?
        for port in ports {
            if let watts = port.milli("Watts", in: 0 ... 250) { sum = (sum ?? 0) + watts }
        }
        return sum
    }

    private func fillTimes(_ reading: inout Reading, source: NSDictionary) {
        guard let battery = reading.battery, battery != 0 else { return }
        let charging = battery > 0
        let average = source.number(charging ? "AvgTimeToFull" : "AvgTimeToEmpty")
        var minutes = capacity(average)
        if minutes == nil, reading.connected == false || charging {
            minutes = capacity(source.number("TimeRemaining"))
        }
        if minutes == nil, let remaining = reading.remainingMAh, let volts = source.milli("Voltage", in: 5 ... 25) {
            let amount = charging ? reading.fullMAh.map { $0 - remaining } : remaining
            if let amount, amount > 0 {
                let estimate = Double(amount) * volts * 0.06 / abs(battery)
                if estimate > 0, estimate < 65_535 { minutes = Int(estimate.rounded(.up)) }
            }
        }
        if charging { reading.minutesToFull = minutes } else { reading.minutesToEmpty = minutes }
    }
}
