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
            PowerMetric(title: "평균", value: watts(stats.average))
            PowerMetric(title: "최대", value: watts(stats.peak))
            PowerMetric(title: "누적", value: energy)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    var periodPicker: some View {
        Picker("조회 기간", selection: period) {
            ForEach(Period.allCases) { period in
                Text(period.title).tag(period)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(width: overview ? 360 : 312)
    }
}
