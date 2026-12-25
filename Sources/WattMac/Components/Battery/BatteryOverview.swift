import SwiftUI

struct BatteryOverview: View {
    let reading: Reading

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("배터리").font(Typography.sectionTitle)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Ink.muted)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(MenuMetric.percent.text(reading)).font(.system(size: 32, weight: .semibold))
                Spacer()
                Text(reading.batteryStatus)
                    .foregroundStyle((reading.battery ?? 0) < 0 ? Ink.drain : Ink.muted)
            }
            Meter(value: reading.percent, maximum: 100, color: Ink.charge)
            metricRow("온도", MenuMetric.temperature.text(reading))
            metricRow("최대 용량", measurement(reading.health, unit: "%", decimals: 0))
            metricRow("충전 사이클", reading.cycles.map { "\($0)회" } ?? "—")
        }
    }
}
