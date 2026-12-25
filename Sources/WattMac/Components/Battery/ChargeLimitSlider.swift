import SwiftUI

struct ChargeLimitSlider: View {
    let reading: Reading
    let showStatus: Bool
    let showFullCharge: Bool
    @StateObject private var controller: ChargeLimitController

    init(reading: Reading, showStatus: Bool, showFullCharge: Bool, service: ChargeLimit = .shared) {
        self.reading = reading
        self.showStatus = showStatus
        self.showFullCharge = showFullCharge
        _controller = StateObject(wrappedValue: ChargeLimitController(service: service))
    }

    var body: some View {
        VStack(spacing: 0) {
            if showStatus {
                let connection = Text(reading.connectionStatus)
                let status = Text(controller.state.policy.status(reading))
                ViewThatFits(in: .horizontal) {
                    HStack {
                        connection
                        Spacer()
                        status
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        connection
                        status
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.callout)
                .foregroundStyle(Ink.muted)
                .padding(.bottom, 10)
            }
            Divider().overlay(Ink.rule)
            slider
            if showFullCharge && controller.state.policy.canChargeToFull(reading) {
                Button(action: controller.chargeToFull) {
                    Label(
                        String(localized: "지금 완전히 충전", bundle: .wattMac, comment: "One-time charge button"),
                        systemImage: "battery.100percent.bolt"
                    )
                    .frame(maxWidth: .infinity)
                }
                .disabled(controller.busy)
                .help(String(localized: "기존 설정을 유지하고 이번에만 100%까지 충전합니다.", bundle: .wattMac))
                .padding(.bottom, 10)
            }
            if showFullCharge && controller.overrideFailed {
                Text(String(localized: "일시 충전을 요청하지 못했습니다. 충전 상태를 확인하세요.", bundle: .wattMac))
                    .foregroundStyle(Ink.drain).font(.caption).padding(.bottom, 8)
            }
        }
        .task { await controller.refresh() }
        .onChange(of: reading.connected) { controller.reloadIfIdle() }
        .onChange(of: reading.isCharging) { controller.reloadIfIdle() }
    }

    private var slider: some View {
        HStack(spacing: 10) {
            let title = String(localized: "충전 한도", bundle: .wattMac)
            Text(title).font(.callout.weight(.medium))
            if case let .ready(levels, _, _) = controller.state {
                let selected = levels[Int(controller.position)]
                ChargeLimitTrack(
                    position: $controller.position,
                    steps: levels.count - 1,
                    onEditingChanged: controller.editingChanged
                )
                .onChange(of: controller.position) { controller.applySelection() }
                .disabled(controller.busy)
                .opacity(controller.busy ? 0.55 : 1)
                .accessibilityLabel(title)
                .accessibilityValue(Text(verbatim: "\(selected)%"))
                .help(String(localized: "macOS의 충전 한도를 변경합니다. 100%는 한도 해제입니다.", bundle: .wattMac))
                Text(verbatim: "\(selected)%").fontWeight(.semibold).frame(width: 42, alignment: .trailing)
                if controller.failed {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(Ink.drain)
                        .help(String(localized: "충전 한도가 적용되지 않아 시스템 설정값을 표시합니다.", bundle: .wattMac))
                }
            } else {
                ChargeLimitTrack.rail.opacity(0.55).accessibilityHidden(true)
                if controller.busy {
                    Text(String(localized: "확인 중", bundle: .wattMac)).foregroundStyle(Ink.muted)
                } else if controller.state == .unsupported {
                    Text(String(localized: "지원 안 함", bundle: .wattMac)).foregroundStyle(Ink.muted)
                } else {
                    Button(String(localized: "다시 시도", bundle: .wattMac)) { Task { await controller.refresh() } }
                        .buttonStyle(.borderless)
                        .help(String(localized: "macOS 충전 한도를 확인할 수 없습니다.", bundle: .wattMac))
                }
            }
        }
        .tint(Ink.charge)
        .controlSize(.small)
        .frame(height: 36)
    }
}
