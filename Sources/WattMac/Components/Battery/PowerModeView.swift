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
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    heading
                    Spacer(minLength: 0)
                    action
                }
                VStack(alignment: .leading, spacing: 3) {
                    heading
                    action
                }
            }
            HStack(spacing: 2) {
                ForEach(PowerMode.allCases, id: \.self) { mode in
                    let selected = controller.settings?.current == mode
                    let supported = controller.settings?.supports(mode) == true
                    let unsupported = !supported && controller.settings != nil
                    let title = mode.title
                    Button { controller.apply(mode) } label: {
                        ViewThatFits(in: .horizontal) {
                            Label(title, systemImage: mode.symbol).labelStyle(.titleAndIcon)
                            Text(title)
                        }
                        .font(.callout)
                        .fontWeight(selected ? .semibold : .regular)
                        .foregroundStyle(selected ? Ink.canvas : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 24)
                        .background(selected ? Ink.use : Color.clear, in: RoundedRectangle(cornerRadius: 5))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityValue(unsupported ? String(localized: "지원 안 함", bundle: .wattMac) : "")
                    .help(
                        unsupported
                            ? String(localized: "이 전원에서는 지원하지 않습니다.", bundle: .wattMac)
                            : title
                    )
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

    private var heading: some View {
        HStack(spacing: 6) {
            Text(String(localized: "에너지 모드", bundle: .wattMac)).font(.callout.weight(.medium))
            if let connected = controller.connected {
                let source = connected
                    ? String(localized: "전원 어댑터", bundle: .wattMac)
                    : String(localized: "배터리", bundle: .wattMac)
                Text(source).foregroundStyle(Ink.muted)
            }
        }
    }

    @ViewBuilder private var action: some View {
        if controller.connected == nil {
            Text(String(localized: "전원 확인 불가", bundle: .wattMac)).foregroundStyle(Ink.muted)
        } else if controller.busy {
            let status = controller.settings == nil
                ? String(localized: "확인 중", bundle: .wattMac)
                : String(localized: "변경 중", bundle: .wattMac)
            Text(status).foregroundStyle(Ink.muted)
        } else if controller.settings == nil {
            Button(String(localized: "다시 읽기", bundle: .wattMac), action: controller.reload)
                .buttonStyle(.borderless)
        } else if controller.settings?.supports(.automatic) == false {
            Text(String(localized: "지원 안 함", bundle: .wattMac)).foregroundStyle(Ink.muted)
        } else if controller.requiresApproval {
            Button(String(localized: "로그인 항목에서 허용…", bundle: .wattMac), action: controller.openPermissions)
                .buttonStyle(.borderless)
        } else if controller.needsRegistration {
            let title = controller.repair
                ? String(localized: "도우미 다시 등록…", bundle: .wattMac)
                : String(localized: "모드 변경 허용…", bundle: .wattMac)
            Button(title, action: controller.register)
                .buttonStyle(.borderless)
                .help(String(
                    localized: "에너지 모드만 변경할 수 있는 백그라운드 도우미를 등록합니다. 시스템 설정에서 관리자 승인이 필요합니다.",
                    bundle: .wattMac
                ))
        } else {
            Button(String(localized: "권한 관리…", bundle: .wattMac), action: controller.openPermissions)
                .buttonStyle(.borderless)
                .help(String(
                    localized: "로그인 항목에서 WattMac의 백그라운드 실행을 끄면 모드 변경 권한이 해제됩니다.",
                    bundle: .wattMac
                ))
        }
    }
}
