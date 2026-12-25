import SwiftUI

struct BatteryOverview: View {
    let reading: Reading

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(String(localized: "배터리", bundle: .wattMac)).font(Typography.sectionTitle)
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
            metricRow(String(localized: "온도", bundle: .wattMac), MenuMetric.temperature.text(reading))
            metricRow(
                String(localized: "최대 용량", bundle: .wattMac),
                measurement(reading.health, unit: "%", decimals: 0)
            )
            metricRow(
                String(localized: "충전 사이클", bundle: .wattMac),
                reading.cycles.map { String(localized: "\($0.formatted())회", bundle: .wattMac) } ?? "—"
            )
        }
    }
}
