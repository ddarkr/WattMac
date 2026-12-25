import AppKit

extension MonitorController {
    var applicationIcon: NSImage { NSApplication.shared.applicationIconImage }

    func openBatterySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.battery"),
              NSWorkspace.shared.open(url)
        else {
            errorMessage = String(localized: "시스템 설정에서 배터리를 열지 못했습니다.", bundle: .wattMac)
            return
        }
    }
}
