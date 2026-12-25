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
                HStack {
                    Text(reading.connectionStatus)
                    Spacer()
                    Text(controller.state.policy.status(reading))
                }
                .font(.callout)
                .foregroundStyle(Ink.muted)
                .padding(.bottom, 10)
            }
            Divider().overlay(Ink.rule)
            slider
            if showFullCharge && controller.state.policy.canChargeToFull(reading) {
                Button(action: controller.chargeToFull) {
                    Label("지금 완전히 충전", systemImage: "battery.100percent.bolt")
                        .frame(maxWidth: .infinity)
                }
                .disabled(controller.busy)
                .help("기존 설정을 유지하고 이번에만 100%까지 충전합니다.")
                .padding(.bottom, 10)
            }
            if showFullCharge && controller.overrideFailed {
                Text("일시 충전을 요청하지 못했습니다. 충전 상태를 확인하세요.")
                    .foregroundStyle(Ink.drain).font(.caption).padding(.bottom, 8)
            }
        }
        .task { await controller.refresh() }
        .onChange(of: reading.connected) { controller.reloadIfIdle() }
        .onChange(of: reading.isCharging) { controller.reloadIfIdle() }
    }

    private var slider: some View {
        HStack(spacing: 10) {
            Text("충전 한도").font(.callout.weight(.medium))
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
                .accessibilityLabel("충전 한도")
                .accessibilityValue("\(selected)%")
                .help("macOS의 충전 한도를 변경합니다. 100%는 한도 해제입니다.")
                Text("\(selected)%").fontWeight(.semibold).frame(width: 42, alignment: .trailing)
                if controller.failed {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(Ink.drain)
                        .help("충전 한도가 적용되지 않아 시스템 설정값을 표시합니다.")
                }
            } else {
                ChargeLimitTrack.rail.opacity(0.55).accessibilityHidden(true)
                if controller.busy {
                    Text("확인 중").foregroundStyle(Ink.muted)
                } else if controller.state == .unsupported {
                    Text("지원 안 함").foregroundStyle(Ink.muted)
                } else {
                    Button("다시 시도") { Task { await controller.refresh() } }
                        .buttonStyle(.borderless)
                        .help("macOS 충전 한도를 확인할 수 없습니다.")
                }
            }
        }
        .tint(Ink.charge)
        .controlSize(.small)
        .frame(height: 36)
    }
}
