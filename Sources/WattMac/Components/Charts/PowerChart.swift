import Charts
import SwiftUI

extension Period {
    var title: String {
        switch self {
        case .five: "5분"
        case .fifteen: "15분"
        case .thirty: "30분"
        case .hour: "1시간"
        case .day: "일간"
        case .week: "주간"
        case .month: "월간"
        }
    }
}

struct PowerChart: View {
    let points: [PowerPoint]
    let compact: Bool
    var period: Period = .fifteen
    var end: Date = .now
    var average: Double?
    var peak: Double?

    var body: some View {
        if points.isEmpty {
            Text("소비 전력이 기록되면 여기에 표시됩니다.")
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
                                Text("\(power.formatted()) W")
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
                RuleMark(y: .value("평균 소비 전력", average))
                    .foregroundStyle(Ink.use.opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
            }
            if let peak, let high = points.first(where: { $0.watts == peak }) {
                PointMark(x: .value("시각", high.date), y: .value("최대 소비 전력", peak))
                    .foregroundStyle(Ink.use)
                    .symbolSize(24)
                    .annotation(position: .top, overflowResolution: .init(x: .fit, y: .disabled)) {
                        Text("최대 \(watts(peak))")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 4)
                            .background(Ink.dashboard)
                    }
            }
        }
        .chartLegend(.hidden)
        .chartXScale(domain: period.start(at: end) ... end, range: .plotDimension(startPadding: 4, endPadding: 4))
        .chartYScale(range: .plotDimension(startPadding: 4, endPadding: peak == nil ? 8 : 26))
        .chartPlotStyle { $0.clipped() }
        .accessibilityLabel("\(period.title) Mac 소비 전력")
    }

    @ChartContentBuilder
    private func marks(in points: [PowerPoint], at index: Int) -> some ChartContent {
        let point = points[index]
        let time = PlottableValue.value("시각", point.date)
        let power = PlottableValue.value("소비 전력(W)", point.watts)
        let series = PlottableValue.value("측정 구간", point.segment)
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
