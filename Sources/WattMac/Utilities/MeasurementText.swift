import Foundation

func measurement(_ value: Double?, unit: String, decimals: Int) -> String {
    guard let value else { return "—" }
    return value.formatted(.number.precision(.fractionLength(decimals))) + unit
}

func capacity(_ value: Int?) -> String {
    value.map { $0.formatted() + " mAh" } ?? "—"
}

func duration(_ minutes: Int?) -> String {
    guard let minutes else { return "—" }
    let hours = minutes / 60
    let remainder = minutes % 60
    if hours == 0 { return String(localized: "\(minutes)분", bundle: .wattMac) }
    if remainder == 0 { return String(localized: "\(hours)시간", bundle: .wattMac) }
    return String(localized: "\(hours)시간 \(remainder)분", bundle: .wattMac)
}
