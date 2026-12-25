import Foundation
import IOKit

final class EnergyReader {
    private let reports = EnergyReports()
    private var apps = AppUsage()

    func update(_ reading: inout Reading, includeApps: Bool) {
        let power = reports?.sample(system: reading.system)
        reading.cpu = power?[.cpu]
        reading.gpu = power?[.gpu]
        reading.ane = power?[.ane]
        reading.memory = power?[.memory]
        reading.dcs = power?[.dcs]
        reading.packageWatts = power?[.chip]
        if !includeApps { apps = AppUsage() }
        reading.apps = includeApps ? apps.sample() : []
    }

    func reset() {
        reports?.reset()
        apps = AppUsage()
    }
}

enum EnergyDomain: String {
    case cpu = "CPU Energy"
    case gpu = "GPU Energy"
    case ane = "ANE"
    case memory = "DRAM"
    case dcs = "DCS"
    case chip = "Package Energy"

    init?(channel: String) {
        var name = channel[...]
        if name.hasPrefix("DIE_") {
            let parts = name.split(separator: "_", maxSplits: 2)
            guard parts.count == 3, Int(parts[1]) != nil else { return nil }
            name = parts[2]
        }
        if name.hasPrefix("ANE") || name.hasPrefix("DRAM") || name.hasPrefix("DCS") {
            while name.last?.isNumber == true { name.removeLast() }
        }
        self.init(rawValue: String(name))
    }
}

struct EnergyCounter {
    private let joules: Double
    private var baseline: (value: Int64, time: Double)?

    init?(unit: String) {
        switch unit.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "J": joules = 1
        case "mJ": joules = 1e-3
        case "uJ", "µJ", "μJ": joules = 1e-6
        case "nJ": joules = 1e-9
        default: return nil
        }
    }

    mutating func watts(_ value: Int64, at time: Double, allowIdle: Bool, system: Double?) -> Double? {
        guard value >= 0 else {
            baseline = nil
            return nil
        }
        let last = baseline
        // An unchanged asynchronous counter hasn't covered another interval yet.
        if !allowIdle, last?.value == value { return nil }
        baseline = (value, time)
        guard let last, value >= last.value, time > last.time else { return nil }
        let power = Double(value - last.value) * joules / (time - last.time)
        // Catch-up after a frozen report can include energy from before subscription.
        // Leave margin for the separately sampled system sensor to lag load changes.
        guard power <= min(300, 100 + 10 * (system ?? 20)) else { return nil }
        return power
    }
}

private final class EnergyReports {
    private typealias CopyGroup =
        @convention(c) (CFString, CFString?, UInt64, UInt64, UInt64) -> Unmanaged<CFMutableDictionary>?
    private typealias Subscribe =
        @convention(c) (
            UnsafeRawPointer?, CFMutableDictionary, UnsafeMutablePointer<Unmanaged<CFMutableDictionary>?>, UInt64,
            CFTypeRef?
        ) -> Unmanaged<CFTypeRef>?
    private typealias Samples =
        @convention(c) (CFTypeRef, CFMutableDictionary, CFTypeRef?) -> Unmanaged<CFDictionary>?
    private typealias Label = @convention(c) (CFDictionary) -> Unmanaged<CFString>?
    private typealias IntegerValue = @convention(c) (CFDictionary, Int32) -> Int64

    private struct Source {
        let subscription: CFTypeRef
        let channels: CFMutableDictionary
        var counters: [String: EnergyCounter] = [:]
    }

    private let library: UnsafeMutableRawPointer
    private let samples: Samples
    private let name: Label
    private let unit: Label
    private let value: IntegerValue
    private var model: Source?
    private var clpc: Source?

    init?() {
        guard let library = dlopen("/usr/lib/libIOReport.dylib", RTLD_LOCAL | RTLD_LAZY) else { return nil }
        func symbol<Function>(_ name: String, _: Function.Type) -> Function? {
            dlsym(library, name).map { unsafeBitCast($0, to: Function.self) }
        }
        guard let copyGroup = symbol("IOReportCopyChannelsInGroup", CopyGroup.self),
              let subscribe = symbol("IOReportCreateSubscription", Subscribe.self),
              let samples = symbol("IOReportCreateSamples", Samples.self),
              let name = symbol("IOReportChannelGetChannelName", Label.self),
              let unit = symbol("IOReportChannelGetUnitLabel", Label.self),
              let value = symbol("IOReportSimpleGetIntegerValue", IntegerValue.self)
        else {
            dlclose(library)
            return nil
        }
        self.library = library
        self.samples = samples
        self.name = name
        self.unit = unit
        self.value = value
        if let group = copyGroup("Energy Model" as CFString, nil, 0, 0, 0)?.takeRetainedValue(),
           let channels = (group as NSDictionary)["IOReportChannels"] as? [NSDictionary] {
            model = Self.source(
                channels.filter { channel in
                    guard let label = name(channel as CFDictionary)?.takeUnretainedValue() else { return false }
                    return EnergyDomain(channel: label as String) != nil
                }, subscribe: subscribe
            )
        }
        clpc = Self.source(CLPC.channels(), subscribe: subscribe)
    }

    deinit {
        model = nil
        clpc = nil
        dlclose(library)
    }

    private static func source(_ channels: [NSDictionary], subscribe: Subscribe) -> Source? {
        guard !channels.isEmpty else { return nil }
        let desired = NSMutableDictionary(dictionary: ["IOReportChannels": NSMutableArray(array: channels)])
        var output: Unmanaged<CFMutableDictionary>?
        let subscription = subscribe(nil, desired as CFMutableDictionary, &output, 0, nil)?.takeRetainedValue()
        let subscribed = output?.takeRetainedValue()
        guard let subscription, let subscribed else { return nil }
        return Source(subscription: subscription, channels: subscribed)
    }

    func reset() {
        model?.counters.removeAll()
        clpc?.counters.removeAll()
    }

    func sample(system: Double?) -> [EnergyDomain: Double] {
        let now = ProcessInfo.processInfo.systemUptime
        var power = read(&model, at: now, system: system)
        power.merge(read(&clpc, at: now, system: system)) { _, preferred in preferred }
        return power
    }

    private func read(_ source: inout Source?, at time: Double, system: Double?) -> [EnergyDomain: Double] {
        guard let subscription = source?.subscription, let subscribed = source?.channels,
              let snapshot = samples(subscription, subscribed, nil)?.takeRetainedValue(),
              let channels = (snapshot as NSDictionary)["IOReportChannels"] as? [NSDictionary]
        else {
            source?.counters.removeAll()
            return [:]
        }
        var values: [EnergyDomain: [String: Int64]] = [:]
        for channel in channels {
            let item = channel as CFDictionary
            guard let label = name(item)?.takeUnretainedValue(),
                  let domain = EnergyDomain(channel: label as String)
            else { continue }
            let key = label as String
            if source?.counters[key] == nil, let units = unit(item)?.takeUnretainedValue() {
                source?.counters[key] = EnergyCounter(unit: units as String)
            }
            values[domain, default: [:]][key] = value(item, 0)
        }
        return source?.counters.power(values, at: time, system: system) ?? [:]
    }
}

extension Dictionary where Key == String, Value == EnergyCounter {
    mutating func power(_ values: [EnergyDomain: [String: Int64]], at time: Double, system: Double?)
        -> [EnergyDomain: Double] {
        var result: [EnergyDomain: Double] = [:]
        // A stationary GPU or ANE is idle only if this source's CPU clock advanced.
        for domain in [EnergyDomain.cpu, .memory, .dcs, .gpu, .ane, .chip] {
            guard let channels = values[domain], !channels.isEmpty else { continue }
            let idle = result[.cpu] != nil && (domain == .gpu || domain == .ane)
            if let aggregate = channels[domain.rawValue] {
                result[domain] = self[domain.rawValue]?.watts(aggregate, at: time, allowIdle: idle, system: system)
            } else {
                var total = 0.0
                var complete = true
                let hasGlobalDCS = domain == .dcs && channels.keys.contains { $0.hasPrefix("DCS") }
                for (label, count) in channels {
                    if domain == .dcs, label.hasPrefix("DIE_") {
                        // Don't mix global and per-die reports, or a die total with its numbered channels.
                        if hasGlobalDCS { continue }
                        if label.last?.isNumber == true, let end = label.range(of: "DCS")?.upperBound,
                           channels[String(label[..<end])] != nil { continue }
                    }
                    if let watts = self[label]?.watts(count, at: time, allowIdle: idle, system: system) {
                        total += watts
                    } else {
                        complete = false
                    }
                }
                if complete { result[domain] = total }
            }
        }
        return result
    }
}

private enum CLPC {
    // macOS 27.2 aggregate report IDs: https://github.com/vladkens/macmon/blob/main/src/clpc.rs
    // High words select CPU, GPU, ANE, DRAM, DCS and package. Low words are driver-specific.
    private static let keys: [String: [UInt64]] = [
        "AppleT6000CLPCv3": [0x4747_9059, 0x4519_bf1e, 0x9aaa_17f8, 0xd6ca_0cfb, 0x05ca_c729, 0x3c7a_f4b5],
        "AppleT6002CLPC": [0xb501_816b, 0x9e2c_3e8b, 0x14d5_a574, 0x7670_4b08, 0x2d7b_7fb2, 0xe16c_1380],
        "AppleT6020CLPC": [0xe301_cd75, 0x8f34_cc7a, 0x7415_fb0f, 0x2624_4bb6, 0x5f31_a20f, 0x9877_104c],
        "AppleT6022CLPC": [0x76f5_fd21, 0x9062_4499, 0x3c09_7307, 0xe8f2_ddf9, 0xfa86_5a91, 0xef56_ddf3],
        "AppleT6030CLPC": [0xbe03_a01a, 0x472d_6c9c, 0xb899_0c38, 0x2380_9c0f, 0xb594_4c6a, 0xd9ac_8450],
        "AppleT6031CLPC": [0xd81e_0084, 0x1085_f98b, 0x313a_3be1, 0x65ff_699d, 0x10cb_1f6a, 0xfc3f_ce99],
        "AppleT6032CLPC": [0xf4a2_1308, 0x85e8_0513, 0x63dc_8e25, 0x63dc_aae5, 0x8cc1_3c13, 0xfaa8_ecc3],
        "AppleT6041CLPC": [0x263c_f1f0, 0x22e4_cf59, 0x7849_fb5c, 0xfe93_2624, 0x8fc8_575c, 0xf708_48a3],
        "AppleT6050CLPC": [0xd3ab_60bb, 0x27cd_4ce5, 0x8c0f_1c59, 0xf3c8_1737, 0x3d89_affa, 0x958c_fda5],
        "AppleT6050dCLPC": [0x18b3_010e, 0xedec_a11a, 0x188b_d883, 0xa331_96f9, 0x0b3c_717e, 0x9ee7_9a95],
        "AppleT8103CLPCv3": [0x2cdd_31f2, 0x21be_cf42, 0x0667_fb81, 0xc0c2_0839, 0x31d3_e1e7, 0xd685_8d06],
        "AppleT8112CLPC": [0xb543_5137, 0x638d_9d52, 0xea08_9c36, 0x8b6e_0faa, 0x9a6e_145a, 0x824b_cad4],
        "AppleT8122CLPC": [0x54b5_1c99, 0xce2d_d9dc, 0x960a_fe2f, 0x0b96_41d3, 0x0d80_2b66, 0x9709_cb31],
        "AppleT8132CLPC": [0x4a85_4d94, 0x3b3e_3b79, 0x1ff4_a9ec, 0x9a44_d225, 0xe340_48d2, 0x6ab9_90d0],
        "AppleT8140CLPC": [0x9bf5_4436, 0xef70_589c, 0x569d_941b, 0x035f_5005, 0x5344_2391, 0x7f14_616c],
        "AppleT8142CLPC": [0x4370_8744, 0x6a01_0933, 0xbc5e_fdf0, 0xe136_33aa, 0x2b8d_7fec, 0xa65a_b9a8],
        "AppleT8152CLPC": [0x485d_4bfc, 0x1178_4654, 0x9380_c6bb, 0xe17c_13bf, 0x4e80_dc41, 0xf6ed_063b]
    ]

    static func channels() -> [NSDictionary] {
        guard ProcessInfo.processInfo.operatingSystemVersion.majorVersion == 27 else { return [] }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleCLPC"))
        guard service != IO_OBJECT_NULL else { return [] }
        defer { IOObjectRelease(service) }
        var driver: UInt64 = 0
        guard IORegistryEntryGetRegistryEntryID(service, &driver) == KERN_SUCCESS,
              let property = IORegistryEntryCreateCFProperty(service, "CFBundleIdentifier" as CFString, nil, 0),
              let bundle = property.takeRetainedValue() as? String,
              bundle.hasPrefix("com.apple.driver."),
              let ids = keys[String(bundle.dropFirst("com.apple.driver.".count))]
        else { return [] }
        let indices: [(UInt64, EnergyDomain)] = [
            (16, .cpu), (25, .gpu), (24, .ane), (26, .memory), (27, .dcs), (9, .chip)
        ]
        return zip(indices, ids).map { pair, key in
            let report = (pair.0 << 32) | key
            // Simple integer, power category, one element; the unit descriptor is nJ.
            let type: UInt64 = 1 | (2 << 16) | (1 << 32)
            let nanojoules: UInt64 = (3 << 56) | (118 << 32)
            let legend: [Any] = [report, type, pair.1.rawValue]
            return NSMutableDictionary(dictionary: [
                "DriverID": driver, "DriverName": "AppleCLPC", "IOReportGroupName": "CLPC",
                "IOReportSubGroupName": "Energy Counters",
                "IOReportChannelInfo": ["IOReportChannelUnit": nanojoules],
                "LegendChannel": legend
            ])
        }
    }
}
