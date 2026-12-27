import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = MonitorController(prefs: Preferences())
    private let popover = NSPopover()
    private lazy var windows = WindowController(model: model, popover: popover) { [weak self] in
        self?.updateVisibility()
    }
    private lazy var menuBar = MenuBarController(model: model, popover: popover, windows: windows) { [weak self] in
        self?.updateVisibility()
    }
    private var screenOff = false
    private var sleeping = false

    func applicationDidFinishLaunching(_: Notification) {
        model.prefs.applyAppearance()
        menuBar.install()
        let center = NSWorkspace.shared.notificationCenter
        for name in [
            NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification,
            NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification
        ] {
            center.addObserver(self, selector: #selector(powerChanged(_:)), name: name, object: nil)
        }
        model.start()
        UpdateRelaunch.didLaunch()
        UpdateController.shared.start()
    }

    func applicationWillTerminate(_: Notification) {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        model.stop()
    }

    @objc private func powerChanged(_ notification: Notification) {
        switch notification.name {
        case NSWorkspace.willSleepNotification: sleeping = true
        case NSWorkspace.didWakeNotification: sleeping = false
        case NSWorkspace.screensDidSleepNotification: screenOff = true
        case NSWorkspace.screensDidWakeNotification: screenOff = false
        default: return
        }
        updateVisibility()
    }

    private func updateVisibility() {
        model.setVisibility(
            dashboard: windows.isDashboardVisible,
            popover: popover.isShown, screenOff: screenOff, sleeping: sleeping
        )
    }
}
