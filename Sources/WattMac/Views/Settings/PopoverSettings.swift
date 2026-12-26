import SwiftUI

struct PopoverSettings: View {
    @ObservedObject var prefs: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(String(localized: "메뉴 막대에서 WattMac을 클릭했을 때 보이는 항목을 선택하세요.", bundle: .wattMac))
                .foregroundStyle(Ink.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 22)

            heading(String(localized: "전원 및 충전", bundle: .wattMac))
            VStack(spacing: 0) {
                row(String(localized: "전원 공급원 및 충전 상태", bundle: .wattMac), "powerplug", $prefs.showPowerStatus)
                Divider()
                row(
                    String(localized: "‘지금 완전히 충전’ 버튼", bundle: .wattMac),
                    "battery.100percent.bolt",
                    $prefs.showFullCharge
                )
                Divider()
                row(String(localized: "에너지 모드", bundle: .wattMac), "leaf", $prefs.showPowerMode)
            }
            .settingsGroup()

            heading(String(localized: "전력 및 배터리 정보", bundle: .wattMac))
                .padding(.top, 19)
            VStack(spacing: 0) {
                row(
                    String(localized: "전력 흐름도", bundle: .wattMac),
                    "point.3.connected.trianglepath.dotted",
                    $prefs.showFlow
                )
                Divider()
                row(
                    String(localized: "최근 15분 소비 전력 그래프", bundle: .wattMac),
                    "chart.xyaxis.line",
                    $prefs.showGraph
                )
                Divider()
                row(String(localized: "배터리 상세 정보", bundle: .wattMac), "battery.75percent", $prefs.showBattery)
                Divider()
                row(
                    String(localized: "많은 에너지를 사용하는 앱", bundle: .wattMac),
                    "square.3.layers.3d",
                    $prefs.showEnergyApps
                )
            }
            .settingsGroup()

            VStack(spacing: 0) {
                row(
                    String(localized: "배터리 설정 바로가기", bundle: .wattMac),
                    "arrow.up.forward.square",
                    $prefs.showBatterySettings
                )
            }
            .settingsGroup()
            .padding(.top, 19)
        }
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .font(.body.weight(.semibold))
            .accessibilityAddTraits(.isHeader)
            .padding(.leading, 2)
            .padding(.bottom, 8)
    }

    private func row(_ title: String, _ symbol: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Ink.muted)
                    .frame(width: 21)
                    .accessibilityHidden(true)
                Text(title)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
        .toggleStyle(.switch)
        .frame(minHeight: 39)
    }
}
