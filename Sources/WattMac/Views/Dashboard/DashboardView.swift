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
    private let tabWidth: CGFloat = 84
    private let tabSpacing: CGFloat = 4
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { window in
            dashboard(titlebarHeight: max(36, window.safeAreaInsets.top))
        }
    }

    private func dashboard(titlebarHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            MonitorHeader(model: model, titlebarHeight: titlebarHeight, settings: settings)
                .padding(.leading, 92)
                .padding(.trailing, Spacing.dashboardInset)
                .overlay(alignment: .top) { tabs.frame(height: titlebarHeight) }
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
        .ignoresSafeArea(.container, edges: .top)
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

    @ViewBuilder
    private var tabs: some View {
        if #available(macOS 26, *) {
            let index = Page.allCases.prefix { $0 != page }.count
            tabButtons
                .background(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(colorScheme == .dark ? 0.18 : 0.9).gradient)
                        .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                        .frame(width: tabWidth)
                        .padding(.leading, CGFloat(index) * (tabWidth + tabSpacing))
                }
                .padding(3)
                .glassEffect(.regular, in: .capsule)
                .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: page)
        } else {
            tabButtons
        }
    }

    private var tabButtons: some View {
        HStack(spacing: tabSpacing) {
            ForEach(Page.allCases, id: \.self) { tab in
                Button { page = tab } label: {
                    Text(tab.title)
                        .fontWeight(page == tab ? .semibold : .medium)
                        .foregroundStyle(page == tab ? Color.primary : Ink.muted)
                        .frame(width: tabWidth, height: 28)
                        .background {
                            if #unavailable(macOS 26) {
                                Capsule().fill(.primary.opacity(page == tab ? 0.13 : 0))
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(page == tab ? .isSelected : [])
            }
        }
    }
}
