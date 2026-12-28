import SwiftUI

struct DashboardView: View {
    private enum Page: CaseIterable {
        case overview, flow, details

        var title: String {
            switch self {
            case .overview: String(localized: "개요", bundle: .wattMac)
            case .flow: String(localized: "전력 흐름", bundle: .wattMac)
            case .details: String(localized: "상세 정보", bundle: .wattMac)
            }
        }
    }

    @ObservedObject var model: MonitorController
    let settings: () -> Void
    @State private var page = Page.overview

    var body: some View {
        let header = MonitorHeader(model: model, compact: false, settings: settings)
        VStack(spacing: 0) {
            header.errorBanner
                .padding(.horizontal, Spacing.dashboardInset)
            if #unavailable(macOS 26) {
                Divider()
            }
            GeometryReader { proxy in
                ScrollView {
                    let flow = PowerFlow(model.reading)
                    if page == .details {
                        DetailsView(reading: model.reading, flow: flow)
                            .padding(24)
                    } else {
                        historyPage(flow: flow)
                            .padding(.horizontal, Spacing.dashboardInset)
                            .frame(minHeight: proxy.size.height)
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .id(page)
            }
        }
        .monospacedDigit()
        .background(Ink.dashboard)
        .toolbar {
            ToolbarItem(placement: .navigation) { header.brand }
            ToolbarItem(placement: .principal) {
                Picker(selection: $page) {
                    ForEach(Page.allCases, id: \.self) { tab in
                        Text(tab.title).tag(tab)
                    }
                } label: {
                    Text(verbatim: "WattMac")
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 266)
            }
            ToolbarItem { Spacer() }
            ToolbarItem(placement: .primaryAction) {
                header.controls
                    .monospacedDigit()
                    .padding(.trailing, 16)
            }
        }
    }

    @ViewBuilder
    private func historyPage(flow: PowerFlow) -> some View {
        let history = DashboardHistory(model: model, period: $model.period, overview: page == .overview)
        if page == .overview {
            OverviewView(reading: model.reading, flow: flow, history: history) { page = .details }
        } else {
            PowerFlowView(reading: model.reading, flow: flow, history: history) { page = .details }
        }
    }
}
