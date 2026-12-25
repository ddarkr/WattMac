import Combine
import Foundation

enum MenuMetric: String, CaseIterable, Identifiable {
    case system, input, battery, percent, temperature

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: String(localized: "Mac 소비 전력", bundle: .wattMac)
        case .input: String(localized: "어댑터 입력", bundle: .wattMac)
        case .battery: String(localized: "배터리 충전·방전 전력", bundle: .wattMac)
        case .percent: String(localized: "배터리 잔량", bundle: .wattMac)
        case .temperature: String(localized: "배터리 온도", bundle: .wattMac)
        }
    }

    var symbol: String {
        switch self {
        case .system: "laptopcomputer"
        case .input: "powerplug.fill"
        case .battery: "bolt.fill"
        case .percent: "battery.75percent"
        case .temperature: "thermometer.medium"
        }
    }

    func text(_ reading: Reading) -> String {
        switch self {
        case .system:
            guard let value = reading.system else { return "—" }
            return (reading.estimatedSystem ? "≈" : "") + watts(value)
        case .input:
            guard let value = reading.input else { return "—" }
            return (reading.estimatedInput ? "≈" : "") + watts(value)
        case .battery:
            guard let value = reading.battery else { return "—" }
            return (value > 0 ? "+" : "") + watts(value)
        case .percent:
            return reading.percent.map { $0.formatted(.number.precision(.fractionLength(0))) + "%" } ?? "—"
        case .temperature:
            return reading.temperature.map { $0.formatted(.number.precision(.fractionLength(1))) + " °C" } ?? "—"
        }
    }
}

@MainActor
final class Preferences: ObservableObject {
    static let intervals = [1.0, 2, 5, 10, 30, 60]
    static let retentionOptions = [7, 30, 90, 180, 365]
    private let defaults: UserDefaults

    @Published var interval: Double {
        didSet { defaults.set(interval, forKey: "interval") }
    }
    @Published var retentionDays: Int {
        didSet { defaults.set(retentionDays, forKey: "retentionDays") }
    }
    @Published var showPowerStatus: Bool {
        didSet { defaults.set(showPowerStatus, forKey: "showPowerStatus") }
    }
    @Published var showFullCharge: Bool {
        didSet { defaults.set(showFullCharge, forKey: "showFullCharge") }
    }
    @Published var showPowerMode: Bool {
        didSet { defaults.set(showPowerMode, forKey: "showPowerMode") }
    }
    @Published var showEnergyApps: Bool {
        didSet { defaults.set(showEnergyApps, forKey: "showEnergyApps") }
    }
    @Published var showBatterySettings: Bool {
        didSet { defaults.set(showBatterySettings, forKey: "showBatterySettings") }
    }
    @Published var showFlow: Bool {
        didSet { defaults.set(showFlow, forKey: "showFlow") }
    }
    @Published var showGraph: Bool {
        didSet { defaults.set(showGraph, forKey: "showGraph") }
    }
    @Published var showBattery: Bool {
        didSet { defaults.set(showBattery, forKey: "showBattery") }
    }
    @Published var menuItems: [MenuMetric] {
        didSet {
            if menuItems.isEmpty { menuItems = [.system] }
            defaults.set(menuItems.map(\.rawValue), forKey: "menuItems")
        }
    }
    @Published var menuStyles: [MenuMetric: MenuStyle] {
        didSet {
            let values = Dictionary(uniqueKeysWithValues: menuStyles.map { ($0.key.rawValue, $0.value.rawValue) })
            defaults.set(values, forKey: "menuStyles")
        }
    }
    @Published var appearance: String {
        didSet {
            defaults.set(appearance, forKey: "appearance")
            applyAppearance()
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let seconds = defaults.double(forKey: "interval")
        interval = Self.intervals.contains(seconds) ? seconds : 5
        let days = defaults.integer(forKey: "retentionDays")
        retentionDays = Self.retentionOptions.contains(days) ? days : 90
        showPowerStatus = defaults.object(forKey: "showPowerStatus") as? Bool ?? true
        showFullCharge = defaults.object(forKey: "showFullCharge") as? Bool ?? true
        showPowerMode = defaults.object(forKey: "showPowerMode") as? Bool ?? true
        showEnergyApps = defaults.object(forKey: "showEnergyApps") as? Bool ?? true
        showBatterySettings = defaults.object(forKey: "showBatterySettings") as? Bool ?? true
        showFlow = defaults.object(forKey: "showFlow") as? Bool ?? true
        showGraph = defaults.object(forKey: "showGraph") as? Bool ?? true
        showBattery = defaults.object(forKey: "showBattery") as? Bool ?? false
        let mode = defaults.string(forKey: "appearance") ?? "system"
        appearance = ["light", "dark"].contains(mode) ? mode : "system"

        var items: [MenuMetric] = []
        for key in defaults.stringArray(forKey: "menuItems") ?? [] {
            if let item = MenuMetric(rawValue: key), !items.contains(item) { items.append(item) }
        }
        menuItems = items.isEmpty ? [.system] : items
        let saved = defaults.dictionary(forKey: "menuStyles") as? [String: String] ?? [:]
        menuStyles = Dictionary(uniqueKeysWithValues: saved.compactMap { key, value -> (MenuMetric, MenuStyle)? in
            guard let item = MenuMetric(rawValue: key), let style = MenuStyle(rawValue: value),
                  item.styles.contains(style) else { return nil }
            return (item, style)
        })
    }
}
