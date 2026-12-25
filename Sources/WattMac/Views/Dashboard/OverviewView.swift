import SwiftUI

struct OverviewView: View {
    let reading: Reading
    let flow: PowerFlow
    let history: DashboardHistory
    let showDetails: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    flow.mac.caption
                    flow.mac.amount(size: 58, unit: 28)
                }
                .flowDescription(flow.mac)
                Spacer()
                VStack(alignment: .trailing, spacing: 30) {
                    history.periodPicker
                    history.statistics
                }
            }
            .padding(.vertical, 30)
            history.chart
            summary.padding(.bottom, 24)
        }
    }

    private var summary: some View {
        HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 18) {
                Text(String(localized: "전력 공급", bundle: .wattMac)).font(Typography.sectionTitle)
                ForEach([flow.adapter, flow.battery], id: \.symbol) { metric in
                    VStack(alignment: .leading, spacing: Spacing.metricCaption) {
                        metric.caption.foregroundStyle(Ink.muted)
                        metric.amount(size: 23, unit: 13).padding(.leading, 26)
                    }
                    .flowDescription(metric)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Divider()
            VStack(alignment: .leading, spacing: 11) {
                Text(String(localized: "소비 전력 구성", bundle: .wattMac)).font(Typography.sectionTitle)
                LoadBar(flow: flow).padding(.vertical, 4)
                ForEach(flow.loads, id: \.symbol) { load in
                    HStack {
                        Circle().fill(load.value == nil ? Ink.muted : load.color).frame(width: 7, height: 7)
                        Text(load.title).foregroundStyle(Ink.muted)
                        Spacer()
                        load.amount(size: 14, unit: 12)
                    }
                    .flowDescription(load)
                }
            }
            .frame(maxWidth: .infinity)
            Divider()
            Button(action: showDetails) {
                BatteryOverview(reading: reading).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(String(localized: "배터리 상세 정보", bundle: .wattMac))
            .frame(maxWidth: .infinity)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(22)
        .background(Ink.panel, in: RoundedRectangle(cornerRadius: 18))
    }
}
