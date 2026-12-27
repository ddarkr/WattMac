import SwiftUI

struct SettingsView: View {
    private enum Pane {
        case menuBar, popover, general, history

        var title: String {
            switch self {
            case .menuBar: String(localized: "메뉴 막대", bundle: .wattMac)
            case .popover: String(localized: "클릭 시 표시", bundle: .wattMac)
            case .general: String(localized: "일반", bundle: .wattMac)
            case .history: String(localized: "전력 사용 기록", bundle: .wattMac)
            }
        }
    }

    @ObservedObject var model: MonitorController
    @ObservedObject var prefs: Preferences
    @StateObject private var settings: SettingsController
    @State private var pane = Pane.menuBar
    @State private var confirmClear = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(model: MonitorController, prefs: Preferences) {
        self.model = model
        self.prefs = prefs
        _settings = StateObject(wrappedValue: SettingsController(model: model, prefs: prefs))
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(pane.title)
                        .font(.system(size: 21, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                        .padding(.bottom, 19)
                    switch pane {
                    case .menuBar: MenuBarSettings(model: model, prefs: prefs, settings: settings)
                    case .popover: PopoverSettings(prefs: prefs)
                    case .general:
                        general
                        UpdateSettings()
                    case .history: history
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 27)
                .padding(.bottom, 28)
            }
            .id(pane)
            .padding(.top, 28)
            .background(Ink.dashboard)
        }
        .ignoresSafeArea(.container, edges: .top)
        .tint(Ink.use)
        .onReceive(settings.windowBecameKey) { _ in
            settings.refreshLoginStatus()
        }
        .alert(
            "WattMac",
            isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { if !$0 { model.errorMessage = nil } }
            )
        ) {
            Button(String(localized: "확인", bundle: .wattMac)) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 36, height: 36)
                    .accessibilityHidden(true)
                Text("WattMac")
                    .font(.system(size: 17, weight: .bold))
            }
            .padding(.leading, 7)
            sidebarHeading(String(localized: "화면 구성", bundle: .wattMac))
            navigationButton(.menuBar, symbol: "menubar.rectangle")
            navigationButton(.popover, symbol: "macwindow")
            sidebarHeading(String(localized: "앱 관리", bundle: .wattMac))
            navigationButton(.general, symbol: "gearshape")
            navigationButton(.history, symbol: "clock.arrow.circlepath")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.top, 45)
        .frame(width: 190)
        .background {
            if reduceTransparency {
                Color(nsColor: .windowBackgroundColor)
            } else {
                SidebarMaterial()
            }
        }
    }

    private func sidebarHeading(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
            .padding(.leading, 11)
            .padding(.top, 21)
            .padding(.bottom, 7)
    }

    private func navigationButton(_ destination: Pane, symbol: String) -> some View {
        let selected = destination == pane
        return Button {
            pane = destination
        } label: {
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(selected ? Ink.use : Ink.muted)
                    .frame(width: 21)
                    .accessibilityHidden(true)
                Text(destination.title)
                    .fontWeight(selected ? .semibold : .regular)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, minHeight: 35, alignment: .leading)
            .background(Ink.use.opacity(selected ? 0.14 : 0), in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .padding(.bottom, 3)
    }

    private var general: some View {
        VStack(spacing: 0) {
            Toggle(isOn: $settings.launchAtLogin) {
                Text(String(localized: "로그인 시 자동 실행", bundle: .wattMac))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            .frame(minHeight: 42)
            if settings.requiresApproval {
                Divider()
                VStack(alignment: .leading, spacing: 8) {
                    Text(String(localized: "자동 실행하려면 로그인 항목에서 허용하세요.", bundle: .wattMac))
                        .foregroundStyle(Ink.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(String(localized: "로그인 항목 열기…", bundle: .wattMac), action: settings.openLoginItems)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 12)
            }
            Divider()
            let appearance = String(localized: "화면 모드", bundle: .wattMac)
            Text(appearance)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 10)
                .accessibilityHidden(true)
            Picker(appearance, selection: $prefs.appearance) {
                Text(String(localized: "시스템 설정", bundle: .wattMac)).tag("system")
                Text(String(localized: "라이트", bundle: .wattMac)).tag("light")
                Text(String(localized: "다크", bundle: .wattMac)).tag("dark")
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.bottom, 14)
        }
        .settingsGroup()
    }

    private var history: some View {
        VStack(spacing: 0) {
            let retention = String(localized: "보관 기간", bundle: .wattMac)
            HStack {
                Text(retention).accessibilityHidden(true)
                Spacer()
                Picker(retention, selection: $prefs.retentionDays) {
                    ForEach(Preferences.retentionOptions, id: \.self) { days in
                        Text(String(localized: "\(days)일", bundle: .wattMac)).tag(days)
                    }
                }
                .labelsHidden()
                .fixedSize()
                .onChange(of: prefs.retentionDays) { model.retentionChanged() }
            }
            .frame(minHeight: 42)
            Text(String(
                localized: "기록은 이 Mac에만 저장됩니다. 보관 기간을 줄이면 기간이 지난 기록은 바로 삭제됩니다.",
                bundle: .wattMac
            ))
            .font(Typography.annotation)
            .foregroundStyle(Ink.muted)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 12)
            Divider()
            historyActions
                .padding(.vertical, 12)
        }
        .settingsGroup()
    }

    private var historyActions: some View {
        HStack {
            Button(
                String(localized: "CSV로 내보내기…", bundle: .wattMac),
                systemImage: "square.and.arrow.up",
                action: settings.export
            )
            Spacer()
            Button(String(localized: "기록 모두 삭제…", bundle: .wattMac), role: .destructive) {
                confirmClear = true
            }
            .foregroundStyle(.red)
            .confirmationDialog(
                String(localized: "전력 사용 기록을 모두 삭제할까요?", bundle: .wattMac),
                isPresented: $confirmClear,
                titleVisibility: .visible
            ) {
                Button(String(localized: "모두 삭제", bundle: .wattMac), role: .destructive) {
                    model.clearHistory()
                }
                Button(String(localized: "취소", bundle: .wattMac), role: .cancel) {}
            } message: {
                Text(String(
                    localized: "이 Mac에 저장된 기록이 모두 삭제됩니다. 이 작업은 되돌릴 수 없습니다.",
                    bundle: .wattMac
                ))
            }
        }
    }
}

private struct SidebarMaterial: NSViewRepresentable {
    func makeNSView(context _: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        return view
    }

    func updateNSView(_: NSVisualEffectView, context _: Context) {}
}

extension View {
    func settingsGroup() -> some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        return padding(.horizontal, 14)
            .background(Ink.panel, in: shape)
            .overlay(shape.strokeBorder(Ink.rule, lineWidth: 0.75))
    }
}
