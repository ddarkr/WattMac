import SwiftUI

struct BatterySummary: View {
    let reading: Reading
    let compact: Bool

    var body: some View {
        if compact {
            ViewThatFits(in: .horizontal) {
                summary(stacked: false)
                summary(stacked: true)
            }
        } else {
            summary(stacked: false)
        }
    }

    private func summary(stacked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: compact ? Spacing.compactMetrics : Spacing.wideMetrics) {
                if !compact {
                    Label(String(localized: "배터리", bundle: .wattMac), systemImage: "battery.100percent")
                        .font(.headline)
                    Divider().overlay(Ink.rule).frame(height: 16)
                }
                PowerMetric(
                    title: String(localized: "온도", bundle: .wattMac),
                    value: measurement(reading.temperature, unit: " °C", decimals: 1),
                    stacked: stacked
                )
                if stacked { Spacer(minLength: 0) }
                PowerMetric(
                    title: String(localized: "최대 용량", bundle: .wattMac),
                    value: measurement(reading.health, unit: "%", decimals: 0),
                    stacked: stacked
                )
                if stacked { Spacer(minLength: 0) }
                PowerMetric(
                    title: compact
                        ? String(localized: "사이클", bundle: .wattMac)
                        : String(localized: "충전 사이클", bundle: .wattMac),
                    value: reading.cycles.map { String(localized: "\($0.formatted())회", bundle: .wattMac) } ?? "—",
                    stacked: stacked
                )
            }
            if compact {
                HStack {
                    PowerMetric(
                        title: String(localized: "남은 용량", bundle: .wattMac),
                        value: capacity(reading.remainingMAh),
                        stacked: stacked
                    )
                    Spacer()
                    if let power = reading.battery, power != 0 {
                        PowerMetric(
                            title: power > 0
                                ? String(localized: "충전 완료까지", bundle: .wattMac)
                                : String(localized: "예상 사용 시간", bundle: .wattMac),
                            value: duration(power > 0 ? reading.minutesToFull : reading.minutesToEmpty),
                            stacked: stacked
                        )
                    }
                }
            }
        }
        .font(compact ? .callout : .body)
    }
}
