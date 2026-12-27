import SwiftUI

struct PopoverView: View {
    static let width: CGFloat = 344
    static let inset: CGFloat = 16

    @ObservedObject var model: MonitorController
    @ObservedObject var prefs: Preferences
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let dashboard: () -> Void
    let settings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            MonitorHeader(model: model, settings: settings)
                .padding(.vertical, 13)
            UpdateNotice()
            ChargeLimitSlider(
                reading: model.reading,
                showStatus: prefs.showPowerStatus,
                showFullCharge: prefs.showFullCharge
            )
            if prefs.showPowerMode {
                Divider().overlay(Ink.rule)
                PowerModeView(connected: model.reading.connected)
                    .padding(.vertical, 10)
            }
            Divider().overlay(Ink.rule).padding(.bottom, 10)
            if prefs.showFlow {
                VerticalFlow(reading: model.reading)
                    .padding(.bottom, 16)
            } else {
                HStack {
                    Text(model.reading.estimatedSystem
                        ? String(localized: "Mac 소비 전력 (추정)", bundle: .wattMac)
                        : String(localized: "Mac 소비 전력", bundle: .wattMac))
                    Spacer()
                    Text(watts(model.reading.system)).font(.title2.bold())
                }
                .padding(.bottom, 16)
            }
            if prefs.showGraph {
                Divider().overlay(Ink.rule)
                VStack(spacing: 4) {
                    HStack {
                        Text(String(localized: "15분 평균", bundle: .wattMac))
                            .font(.callout.weight(.medium))
                            .foregroundStyle(Ink.muted)
                        Spacer()
                        Text(watts(PowerStats(points: model.recent).average)).font(.title3.weight(.semibold))
                    }
                    .accessibilityElement(children: .combine)
                    PowerChart(points: model.recent, compact: true, end: model.reading.date)
                        .frame(height: 50)
                }
                .padding(.vertical, 10)
            }
            if prefs.showBattery {
                Divider().overlay(Ink.rule)
                BatterySummary(reading: model.reading, compact: true)
                    .padding(.vertical, 12)
            }
            if prefs.showEnergyApps {
                Divider().overlay(Ink.rule)
                SignificantEnergyView()
                    .padding(.vertical, 10)
            }
            navigation
        }
        .monospacedDigit()
        .padding(.horizontal, Self.inset)
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
        .background(Ink.canvas.opacity(reduceTransparency ? 1 : 0.12))
    }

    @ViewBuilder
    private var navigation: some View {
        Divider().overlay(Ink.rule)
        let dashboardTitle = String(localized: "대시보드 열기", bundle: .wattMac)
        Button(action: dashboard) {
            HStack {
                Label(dashboardTitle, systemImage: "chart.xyaxis.line")
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Ink.muted).accessibilityHidden(true)
            }
            .font(.body.weight(.medium))
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.return, modifiers: [])
        .accessibilityLabel(dashboardTitle)
        if prefs.showBatterySettings {
            Divider().overlay(Ink.rule)
            Button(action: model.openBatterySettings) {
                HStack {
                    Label(String(localized: "배터리 설정…", bundle: .wattMac), systemImage: "battery.100percent")
                    Spacer()
                    Image(systemName: "arrow.up.forward").foregroundStyle(Ink.muted).accessibilityHidden(true)
                }
                .frame(height: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}
