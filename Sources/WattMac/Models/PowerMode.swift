import Foundation

enum PowerMode: Int, CaseIterable, Sendable {
    case automatic = 0, low = 1, high = 2

    var title: String {
        switch self {
        case .automatic: String(localized: "자동", bundle: .wattMac)
        case .low: String(localized: "저전력", bundle: .wattMac)
        case .high: String(localized: "고성능", bundle: .wattMac)
        }
    }

    var symbol: String {
        switch self {
        case .automatic: "battery.100percent"
        case .low: "battery.25percent"
        case .high: "forward.fill"
        }
    }
}

struct PowerModeSettings: Sendable {
    let current: PowerMode
    private let connected: Bool
    private let unified: Bool
    private let low: Bool
    private let high: Bool

    // `cap` describes the active source only. Don't pair it with the other profile during a cable change.
    init?(connected: Bool, custom: String, capabilities: String) {
        let source = connected ? "AC Power:" : "Battery Power:"
        let features = capabilities.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        guard features.first == "Capabilities for \(source)" else { return nil }
        let values = Self.profile(source, in: custom)
        self.connected = connected
        unified = values["powermode"] != nil
        low = features.contains("lowpowermode") && (unified || values["lowpowermode"] != nil)
        high = features.contains("highpowermode") && (unified || values["highpowermode"] != nil)
        if let raw = values["powermode"] {
            guard let mode = PowerMode(rawValue: raw) else { return nil }
            current = mode
        } else {
            guard values["lowpowermode"] != nil || values["highpowermode"] != nil,
                  let mode = PowerMode(rawValue: values["lowpowermode"] ?? 0), mode != .high,
                  (0 ... 1).contains(values["highpowermode"] ?? 0) else { return nil }
            current = values["highpowermode"] == 1 ? .high : mode
        }
    }

    private static func profile(_ source: String, in custom: String) -> [Substring: Int] {
        var selected = false
        var values: [Substring: Int] = [:]
        for line in custom.split(whereSeparator: \.isNewline) {
            let text = line.trimmingCharacters(in: .whitespaces)
            if text.hasSuffix(":") {
                selected = text == source
            } else if selected {
                let parts = text.split(whereSeparator: \.isWhitespace)
                if parts.count == 2 { values[parts[0]] = Int(parts[1]) }
            }
        }
        return values
    }

    func supports(_ mode: PowerMode) -> Bool {
        switch mode {
        case .automatic: low || high
        case .low: low
        case .high: high
        }
    }

    func arguments(for mode: PowerMode) -> [String]? {
        guard supports(mode) else { return nil }
        let source = connected ? "-c" : "-b"
        if unified { return [source, "powermode", String(mode.rawValue)] }
        var args = [source]
        if low { args += ["lowpowermode", mode == .low ? "1" : "0"] }
        if high { args += ["highpowermode", mode == .high ? "1" : "0"] }
        return args
    }
}
