import Charts
import SwiftUI

extension Period {
    var title: String {
        switch self {
        case .five: String(localized: "5분", bundle: .wattMac)
        case .fifteen: String(localized: "15분", bundle: .wattMac)
        case .thirty: String(localized: "30분", bundle: .wattMac)
        case .hour: String(localized: "1시간", bundle: .wattMac)
        case .day: String(localized: "일간", bundle: .wattMac)
        case .week: String(localized: "주간", bundle: .wattMac)
        case .month: String(localized: "월간", bundle: .wattMac)
        }
    }
}

struct PowerChart: View {
    private static let timeLabel = String(localized: "시각", bundle: .wattMac)
    private static let powerLabel = String(localized: "소비 전력(W)", bundle: .wattMac)
    private static let segmentLabel = String(localized: "측정 구간", bundle: .wattMac)

    let points: [PowerPoint]
    let compact: Bool
    var period: Period = .fifteen
    var end: Date = .now
    var average: Double?
    var peak: Double?

    var body: some View {
        if points.isEmpty {
            Text(String(localized: "소비 전력이 기록되면 여기에 표시됩니다.", bundle: .wattMac))
                .font(.callout)
                .foregroundStyle(Ink.muted)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if compact {
            plot.chartXAxis(.hidden).chartYAxis(.hidden)
        } else {
            plot
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5)) { value in
                        AxisValueLabel(collisionResolution: .greedy) {
                            if let date = value.as(Date.self) {
                                let calendarRange = period == .week || period == .month
                                Text(date, format: calendarRange ? .dateTime.month().day() : .dateTime.hour().minute())
                                    .fixedSize()
                            }
                        }
                        .foregroundStyle(Ink.muted)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .trailing, values: .automatic(desiredCount: 5)) { value in
                        AxisGridLine().foregroundStyle(Ink.rule.opacity(0.65))
                        AxisValueLabel {
                            if let power = value.as(Double.self) {
                                Text(verbatim: "\(power.formatted()) W")
                            }
                        }
                        .foregroundStyle(Ink.muted)
                    }
                }
        }
    }

    private var plot: some View {
        let displayed = period.displayPoints(points)
        return Chart {
            ForEach(displayed.indices, id: \.self) { index in
                marks(in: displayed, at: index)
            }
            if let average, !compact {
                RuleMark(y: .value(String(localized: "평균 소비 전력", bundle: .wattMac), average))
                    .foregroundStyle(Ink.use.opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
            }
            if let peak, let high = points.first(where: { $0.watts == peak }) {
                PointMark(
                    x: .value(Self.timeLabel, high.date),
                    y: .value(String(localized: "최대 소비 전력", bundle: .wattMac), peak)
                )
                .foregroundStyle(Ink.use)
                .symbolSize(24)
                .annotation(position: .top, overflowResolution: .init(x: .fit, y: .disabled)) {
                    Text(String(localized: "최대 \(watts(peak))", bundle: .wattMac))
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 4)
                        .fixedSize()
                        .background(Ink.dashboard)
                }
            }
        }
        .chartLegend(.hidden)
        .chartXScale(domain: period.start(at: end) ... end, range: .plotDimension(startPadding: 4, endPadding: 4))
        .chartYScale(range: .plotDimension(startPadding: 4, endPadding: peak == nil ? 8 : 26))
        .chartPlotStyle { $0.clipped() }
        .accessibilityLabel(String(localized: "\(period.title) Mac 소비 전력", bundle: .wattMac))
    }

    @ChartContentBuilder
    private func marks(in points: [PowerPoint], at index: Int) -> some ChartContent {
        let point = points[index]
        let time = PlottableValue.value(Self.timeLabel, point.date)
        let power = PlottableValue.value(Self.powerLabel, point.watts)
        let series = PlottableValue.value(Self.segmentLabel, point.segment)
        let latest = index == points.count - 1
        let starts = index == 0 || points[index - 1].segment != point.segment
        let ends = latest || points[index + 1].segment != point.segment

        if !(starts && ends) {
            AreaMark(x: time, y: power, series: series, stacking: .unstacked)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Ink.use.opacity(0.24), Ink.use.opacity(0)], startPoint: .top, endPoint: .bottom
                    )
                )
                .alignsMarkStylesWithPlotArea()
                .accessibilityHidden(true)
            LineMark(x: time, y: power, series: series)
                .foregroundStyle(Ink.use)
                .lineStyle(StrokeStyle(lineWidth: 2, lineJoin: .round))
        }
        if latest || (starts && ends) {
            PointMark(x: time, y: power)
                .symbolSize(latest ? 40 : 12)
                .foregroundStyle(Ink.use)
        }
    }
}
