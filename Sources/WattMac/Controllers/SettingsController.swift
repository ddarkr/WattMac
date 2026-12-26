import AppKit
import Combine
import ServiceManagement
import UniformTypeIdentifiers

@MainActor
final class SettingsController: ObservableObject {
    private let model: MonitorController
    private let prefs: Preferences
    @Published private var loginStatus = SMAppService.mainApp.status
    let windowBecameKey = NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)

    init(model: MonitorController, prefs: Preferences) {
        self.model = model
        self.prefs = prefs
    }

    var requiresApproval: Bool { loginStatus == .requiresApproval }

    var launchAtLogin: Bool {
        get { loginStatus == .enabled || requiresApproval }
        set {
            let service = SMAppService.mainApp
            defer { refreshLoginStatus() }
            do {
                if newValue {
                    try service.register()
                } else {
                    try service.unregister()
                }
            } catch {
                model.errorMessage = String(
                    localized: "로그인 항목을 변경하지 못했습니다.\n\(error.localizedDescription)", bundle: .wattMac
                )
            }
        }
    }

    func refreshLoginStatus() {
        loginStatus = SMAppService.mainApp.status
    }

    func openLoginItems() {
        SMAppService.openSystemSettingsLoginItems()
    }

    var availableMetrics: [MenuMetric] {
        MenuMetric.allCases.filter { !prefs.menuItems.contains($0) }
    }

    func setMetric(_ metric: MenuMetric, enabled: Bool) {
        if enabled {
            guard !prefs.menuItems.contains(metric) else { return }
            prefs.menuItems.append(metric)
        } else {
            guard prefs.menuItems.count > 1, let index = prefs.menuItems.firstIndex(of: metric) else { return }
            prefs.menuItems.remove(at: index)
        }
    }

    func moveMetric(_ metric: MenuMetric, to destination: Int) {
        var items = prefs.menuItems
        guard items.indices.contains(destination), let source = items.firstIndex(of: metric),
              source != destination else { return }
        items.remove(at: source)
        items.insert(metric, at: destination)
        prefs.menuItems = items
    }

    func export() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = String(
            localized: "전력 사용 기록.csv", bundle: .wattMac, comment: "Export filename. Keep the .csv extension."
        )
        panel.canCreateDirectories = true
        panel.begin { [model] result in
            if result == .OK, let url = panel.url { model.export(to: url) }
        }
    }
}

extension Preferences {
    func applyAppearance() {
        switch appearance {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: NSApp.appearance = nil
        }
    }
}
