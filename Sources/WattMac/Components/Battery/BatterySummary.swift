import SwiftUI

struct BatterySummary: View {
    let reading: Reading
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: compact ? Spacing.compactMetrics : Spacing.wideMetrics) {
                if !compact {
                    Label(String(localized: "배터리", bundle: .wattMac), systemImage: "battery.100percent")
                        .font(.headline)
                    Divider().overlay(Ink.rule).frame(height: 16)
                }
                PowerMetric(
                    title: String(localized: "온도", bundle: .wattMac),
                    value: measurement(reading.temperature, unit: " °C", decimals: 1)
                )
                PowerMetric(
                    title: String(localized: "최대 용량", bundle: .wattMac),
                    value: measurement(reading.health, unit: "%", decimals: 0)
                )
                PowerMetric(
                    title: compact
                        ? String(localized: "사이클", bundle: .wattMac)
                        : String(localized: "충전 사이클", bundle: .wattMac),
                    value: reading.cycles.map { String(localized: "\($0.formatted())회", bundle: .wattMac) } ?? "—"
                )
            }
            if compact {
                HStack {
                    PowerMetric(
                        title: String(localized: "남은 용량", bundle: .wattMac),
                        value: capacity(reading.remainingMAh)
                    )
                    Spacer()
                    if let power = reading.battery, power > 0 {
                        PowerMetric(
                            title: String(localized: "충전 완료까지", bundle: .wattMac),
                            value: duration(reading.minutesToFull)
                        )
                    } else if let power = reading.battery, power < 0 {
                        PowerMetric(
                            title: String(localized: "예상 사용 시간", bundle: .wattMac),
                            value: duration(reading.minutesToEmpty)
                        )
                    }
                }
            }
        }
        .font(compact ? .callout : .body)
    }
}
