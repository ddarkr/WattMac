import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: MonitorController
    @ObservedObject var prefs: Preferences
    @StateObject private var settings: SettingsController
    @State private var confirmClear = false

    init(model: MonitorController, prefs: Preferences) {
        self.model = model
        self.prefs = prefs
        _settings = StateObject(wrappedValue: SettingsController(model: model, prefs: prefs))
    }

    var body: some View {
        Form {
            general
            menuBar
            Section(String(localized: "팝오버", bundle: .wattMac)) {
                Toggle(String(localized: "전원 공급원 및 충전 상태", bundle: .wattMac), isOn: $prefs.showPowerStatus)
                Toggle(String(localized: "‘지금 완전히 충전’ 버튼 표시", bundle: .wattMac), isOn: $prefs.showFullCharge)
                Toggle(String(localized: "에너지 모드", bundle: .wattMac), isOn: $prefs.showPowerMode)
                Toggle(String(localized: "전력 흐름도", bundle: .wattMac), isOn: $prefs.showFlow)
                Toggle(String(localized: "최근 15분 소비 전력 그래프", bundle: .wattMac), isOn: $prefs.showGraph)
                Toggle(String(localized: "배터리 상세 정보", bundle: .wattMac), isOn: $prefs.showBattery)
                Toggle(String(localized: "많은 에너지를 사용하는 앱", bundle: .wattMac), isOn: $prefs.showEnergyApps)
                Toggle(String(localized: "배터리 설정 바로가기", bundle: .wattMac), isOn: $prefs.showBatterySettings)
            }
            history
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
        .tint(Ink.use)
        .frame(minWidth: 480, idealWidth: 560, idealHeight: 500)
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

    private var general: some View {
        Section(String(localized: "일반", bundle: .wattMac)) {
            Toggle(String(localized: "로그인 시 자동 실행", bundle: .wattMac), isOn: $settings.launchAtLogin)
            if settings.requiresApproval {
                LabeledContent(String(localized: "자동 실행하려면 로그인 항목에서 허용하세요.", bundle: .wattMac)) {
                    Button(String(localized: "로그인 항목 열기…", bundle: .wattMac), action: settings.openLoginItems)
                }
            }
            Picker(String(localized: "화면 모드", bundle: .wattMac), selection: $prefs.appearance) {
                Text(String(localized: "시스템 설정", bundle: .wattMac)).tag("system")
                Text(String(localized: "라이트", bundle: .wattMac)).tag("light")
                Text(String(localized: "다크", bundle: .wattMac)).tag("dark")
            }
            Picker(String(localized: "메뉴 막대 갱신 주기", bundle: .wattMac), selection: $prefs.interval) {
                ForEach(Preferences.intervals, id: \.self) { seconds in
                    Text(String(localized: "\(Int(seconds))초", bundle: .wattMac)).tag(seconds)
                }
            }
        }
    }

    private var menuBar: some View {
        Section {
            let preview = MenuDisplay(items: prefs.menuItems, styles: prefs.menuStyles, reading: model.reading)
            LabeledContent(String(localized: "미리 보기", bundle: .wattMac)) {
                Image(nsImage: preview.image)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 18)
                    .accessibilityLabel(preview.labels.joined(separator: ", "))
            }
            ForEach(settings.orderedMetrics) { metric in
                metricRow(metric)
            }
        } header: {
            Text(String(localized: "메뉴 막대", bundle: .wattMac))
        } footer: {
            Text(String(
                localized: "체크한 항목이 위에서부터 왼쪽 순서로 표시됩니다. 화살표로 순서를 바꿀 수 있습니다.",
                bundle: .wattMac
            ))
        }
    }

    private func metricRow(_ metric: MenuMetric) -> some View {
        let index = prefs.menuItems.firstIndex(of: metric)
        return HStack(spacing: 12) {
            Toggle(
                isOn: Binding(
                    get: { prefs.menuItems.contains(metric) },
                    set: { settings.setMetric(metric, enabled: $0) }
                )
            ) {
                Text(metric.title)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .toggleStyle(.checkbox)
            .disabled(index != nil && prefs.menuItems.count == 1)
            Spacer()
            Picker(
                String(localized: "\(metric.title) 표시 방식", bundle: .wattMac),
                selection: Binding(
                    get: { prefs.menuStyles[metric] ?? .symbolAndValue },
                    set: { prefs.menuStyles[metric] = $0 }
                )
            ) {
                ForEach(metric.styles, id: \.self) { style in
                    Text(style.title).tag(style)
                }
            }
            .labelsHidden()
            .fixedSize()
            if let index {
                ControlGroup {
                    Button(String(localized: "위로", bundle: .wattMac), systemImage: "chevron.up") {
                        settings.moveMetric(at: index, to: index - 1)
                    }
                    .disabled(index == 0)
                    .help(String(localized: "\(metric.title) 위로 이동", bundle: .wattMac))
                    Button(String(localized: "아래로", bundle: .wattMac), systemImage: "chevron.down") {
                        settings.moveMetric(at: index, to: index + 1)
                    }
                    .disabled(index == prefs.menuItems.count - 1)
                    .help(String(localized: "\(metric.title) 아래로 이동", bundle: .wattMac))
                }
                .labelStyle(.iconOnly)
                .controlSize(.small)
                .fixedSize()
            }
        }
    }

    private var history: some View {
        Section {
            Picker(String(localized: "보관 기간", bundle: .wattMac), selection: $prefs.retentionDays) {
                ForEach(Preferences.retentionOptions, id: \.self) { days in
                    Text(String(localized: "\(days)일", bundle: .wattMac)).tag(days)
                }
            }
            .onChange(of: prefs.retentionDays) { model.retentionChanged() }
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
        } header: {
            Text(String(localized: "전력 사용 기록", bundle: .wattMac))
        } footer: {
            Text(String(
                localized: "기록은 이 Mac에만 저장됩니다. 보관 기간을 줄이면 기간이 지난 기록은 바로 삭제됩니다.",
                bundle: .wattMac
            ))
        }
    }
}
