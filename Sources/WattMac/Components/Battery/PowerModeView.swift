import SwiftUI

struct PowerModeView: View {
    let connected: Bool?

    var body: some View {
        PowerModeControls(connected: connected).id(connected)
    }
}

private struct PowerModeControls: View {
    @StateObject private var controller: PowerModeController

    init(connected: Bool?) {
        _controller = StateObject(wrappedValue: PowerModeController(connected: connected))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text("에너지 모드").font(.callout.weight(.medium))
                if let connected = controller.connected {
                    Text(connected ? "전원 어댑터" : "배터리").foregroundStyle(Ink.muted)
                }
                Spacer(minLength: 0)
                action
            }
            HStack(spacing: 2) {
                ForEach(PowerMode.allCases, id: \.self) { mode in
                    let selected = controller.settings?.current == mode
                    let supported = controller.settings?.supports(mode) == true
                    let unsupported = !supported && controller.settings != nil
                    Button { controller.apply(mode) } label: {
                        Label(mode.title, systemImage: mode.symbol)
                            .labelStyle(.titleAndIcon)
                            .font(.callout)
                            .fontWeight(selected ? .semibold : .regular)
                            .foregroundStyle(selected ? Ink.canvas : Color.primary)
                            .frame(maxWidth: .infinity, minHeight: 24)
                            .background(selected ? Ink.use : Color.clear, in: RoundedRectangle(cornerRadius: 5))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityValue(unsupported ? "지원 안 함" : "")
                    .help(unsupported ? "이 전원에서는 지원하지 않습니다." : mode.title)
                    .disabled(!supported || !controller.canApply)
                }
            }
            .padding(2)
            .background(Ink.rule.opacity(0.5), in: RoundedRectangle(cornerRadius: 7))
            if let error = controller.error {
                Text(error).foregroundStyle(Ink.drain).fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.caption)
        .controlSize(.small)
        .task { await controller.refresh() }
        .onReceive(controller.powerChanges) { _ in controller.reload() }
    }

    @ViewBuilder private var action: some View {
        if controller.connected == nil {
            Text("전원 확인 불가").foregroundStyle(Ink.muted)
        } else if controller.busy {
            Text(controller.settings == nil ? "확인 중" : "변경 중").foregroundStyle(Ink.muted)
        } else if controller.settings == nil {
            Button("다시 읽기", action: controller.reload).buttonStyle(.borderless)
        } else if controller.settings?.supports(.automatic) == false {
            Text("지원 안 함").foregroundStyle(Ink.muted)
        } else if controller.requiresApproval {
            Button("로그인 항목에서 허용…", action: controller.openPermissions)
                .buttonStyle(.borderless)
        } else if controller.needsRegistration {
            Button(controller.repair ? "도우미 다시 등록…" : "모드 변경 허용…", action: controller.register)
                .buttonStyle(.borderless)
                .help(
                    "에너지 모드만 변경할 수 있는 백그라운드 도우미를 등록합니다. 시스템 설정에서 관리자 승인이 필요합니다."
                )
        } else {
            Button("권한 관리…", action: controller.openPermissions)
                .buttonStyle(.borderless)
                .help("로그인 항목에서 WattMac의 백그라운드 실행을 끄면 모드 변경 권한이 해제됩니다.")
        }
    }
}
