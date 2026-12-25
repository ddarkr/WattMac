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
            Section("팝오버") {
                Toggle("전원 공급원 및 충전 상태", isOn: $prefs.showPowerStatus)
                Toggle("지금 완전히 충전", isOn: $prefs.showFullCharge)
                Toggle("에너지 모드", isOn: $prefs.showPowerMode)
                Toggle("전력 흐름도", isOn: $prefs.showFlow)
                Toggle("최근 15분 소비 전력 그래프", isOn: $prefs.showGraph)
                Toggle("배터리 상세 정보", isOn: $prefs.showBattery)
                Toggle("많은 에너지를 사용하는 앱", isOn: $prefs.showEnergyApps)
                Toggle("배터리 설정 바로가기", isOn: $prefs.showBatterySettings)
            }
            history
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
        .tint(Ink.use)
        .frame(idealWidth: 560, idealHeight: 500)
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
            Button("확인") { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var general: some View {
        Section("일반") {
            Toggle("로그인 시 자동 실행", isOn: $settings.launchAtLogin)
            if settings.requiresApproval {
                LabeledContent("자동 실행하려면 로그인 항목에서 허용하세요.") {
                    Button("로그인 항목 열기…", action: settings.openLoginItems)
                }
            }
            Picker("화면 모드", selection: $prefs.appearance) {
                Text("시스템 설정").tag("system")
                Text("라이트").tag("light")
                Text("다크").tag("dark")
            }
            Picker("메뉴 막대 갱신 주기", selection: $prefs.interval) {
                ForEach(Preferences.intervals, id: \.self) { seconds in
                    Text("\(Int(seconds))초").tag(seconds)
                }
            }
        }
    }

    private var menuBar: some View {
        Section {
            let preview = MenuDisplay(items: prefs.menuItems, styles: prefs.menuStyles, reading: model.reading)
            LabeledContent("미리 보기") {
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
            Text("메뉴 막대")
        } footer: {
            Text("체크한 항목이 위에서부터 왼쪽 순서로 표시됩니다. 화살표로 순서를 바꿀 수 있습니다.")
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
            }
            .toggleStyle(.checkbox)
            .disabled(index != nil && prefs.menuItems.count == 1)
            Spacer()
            Picker(
                "\(metric.title) 표시 방식",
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
                    Button("위로", systemImage: "chevron.up") {
                        settings.moveMetric(at: index, to: index - 1)
                    }
                    .disabled(index == 0)
                    .help("\(metric.title) 위로 이동")
                    Button("아래로", systemImage: "chevron.down") {
                        settings.moveMetric(at: index, to: index + 1)
                    }
                    .disabled(index == prefs.menuItems.count - 1)
                    .help("\(metric.title) 아래로 이동")
                }
                .labelStyle(.iconOnly)
                .controlSize(.small)
                .fixedSize()
            }
        }
    }

    private var history: some View {
        Section {
            Picker("보관 기간", selection: $prefs.retentionDays) {
                ForEach(Preferences.retentionOptions, id: \.self) { days in
                    Text("\(days)일").tag(days)
                }
            }
            .onChange(of: prefs.retentionDays) { model.retentionChanged() }
            HStack {
                Button("CSV로 내보내기…", systemImage: "square.and.arrow.up", action: settings.export)
                Spacer()
                Button("기록 모두 삭제…", role: .destructive) { confirmClear = true }
                    .confirmationDialog(
                        "전력 사용 기록을 모두 삭제할까요?", isPresented: $confirmClear, titleVisibility: .visible
                    ) {
                        Button("모두 삭제", role: .destructive) { model.clearHistory() }
                        Button("취소", role: .cancel) {}
                    } message: {
                        Text("이 Mac에 저장된 기록이 모두 삭제됩니다. 이 작업은 되돌릴 수 없습니다.")
                    }
            }
        } header: {
            Text("전력 사용 기록")
        } footer: {
            Text("기록은 이 Mac에만 저장됩니다. 보관 기간을 줄이면 기간이 지난 기록은 바로 삭제됩니다.")
        }
    }
}
