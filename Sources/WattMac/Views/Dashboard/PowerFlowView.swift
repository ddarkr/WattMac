import SwiftUI

struct PowerFlowView: View {
    let reading: Reading
    let flow: PowerFlow
    let history: DashboardHistory
    let showDetails: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HorizontalFlow(flow: flow, status: reading.powerStatus)
                .frame(height: 306)
            Divider()
            historyHeader.padding(.vertical, 22)
            history.chart
            Divider()
            HStack {
                BatterySummary(reading: reading, compact: false)
                Spacer()
                Button(action: showDetails) {
                    HStack {
                        Text("상세 정보")
                        Image(systemName: "chevron.right")
                    }
                }
                .buttonStyle(.borderless)
            }
            .padding(.vertical, 20)
        }
    }

    private var historyHeader: some View {
        HStack(spacing: Spacing.compactMetrics) {
            Text("소비 전력 추이").font(Typography.sectionTitle).accessibilityAddTraits(.isHeader)
            history.statistics
            Spacer(minLength: 0)
            history.periodPicker
        }
    }
}
