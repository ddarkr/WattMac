import SwiftUI

struct BatterySummary: View {
    let reading: Reading
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: compact ? Spacing.compactMetrics : Spacing.wideMetrics) {
                if !compact {
                    Label("배터리", systemImage: "battery.100percent").font(.headline)
                    Divider().overlay(Ink.rule).frame(height: 16)
                }
                PowerMetric(title: "온도", value: measurement(reading.temperature, unit: " °C", decimals: 1))
                PowerMetric(title: "최대 용량", value: measurement(reading.health, unit: "%", decimals: 0))
                PowerMetric(
                    title: compact ? "사이클" : "충전 사이클",
                    value: reading.cycles.map { "\($0)회" } ?? "—"
                )
            }
            if compact {
                HStack {
                    PowerMetric(title: "남은 용량", value: capacity(reading.remainingMAh))
                    Spacer()
                    if let power = reading.battery, power > 0 {
                        PowerMetric(title: "충전 완료까지", value: duration(reading.minutesToFull))
                    } else if let power = reading.battery, power < 0 {
                        PowerMetric(title: "예상 사용 시간", value: duration(reading.minutesToEmpty))
                    }
                }
            }
        }
        .font(compact ? .callout : .body)
    }
}
