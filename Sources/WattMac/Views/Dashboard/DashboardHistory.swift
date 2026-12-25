import SwiftUI

@MainActor
struct DashboardHistory {
    let model: MonitorController
    let period: Binding<Period>
    let overview: Bool

    var chart: some View {
        PowerChart(
            points: model.points, compact: false, period: model.period,
            end: model.reading.date, average: model.stats.average,
            peak: overview ? model.stats.peak : nil
        )
        .frame(minHeight: 142, maxHeight: .infinity)
        .padding(.bottom, 26)
    }

    var statistics: some View {
        let stats = model.stats
        let energy = stats.wattHours.map { $0.formatted(.number.precision(.fractionLength(2))) + " Wh" } ?? "—"
        return HStack(spacing: overview ? Spacing.wideMetrics : Spacing.compactMetrics) {
            PowerMetric(title: String(localized: "평균", bundle: .wattMac), value: watts(stats.average))
            PowerMetric(title: String(localized: "최대", bundle: .wattMac), value: watts(stats.peak))
            PowerMetric(title: String(localized: "누적", bundle: .wattMac), value: energy)
        }
        .fixedSize()
    }

    var periodPicker: some View {
        Picker(String(localized: "조회 기간", bundle: .wattMac), selection: period) {
            ForEach(Period.allCases) { period in
                Text(period.title).tag(period)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(width: overview ? 360 : 312)
    }
}
