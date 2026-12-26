import AppKit
import SwiftUI

@MainActor
final class WindowController: NSObject, NSWindowDelegate {
    private let model: MonitorController
    private let popover: NSPopover
    private let updateVisibility: () -> Void
    private var dashboard: NSWindow?
    private var settings: NSWindow?

    init(model: MonitorController, popover: NSPopover, updateVisibility: @escaping () -> Void) {
        self.model = model
        self.popover = popover
        self.updateVisibility = updateVisibility
    }

    var isDashboardVisible: Bool {
        dashboard?.occlusionState.contains(.visible) == true
    }

    @objc func openDashboard() {
        if dashboard == nil {
            dashboard = window(
                title: "WattMac", size: NSSize(width: 1000, height: 706), minimum: NSSize(width: 844, height: 420),
                unified: true,
                content: DashboardView(model: model, settings: { [weak self] in self?.openSettings() })
            )
        }
        present(dashboard)
    }

    @objc func openSettings() {
        if settings == nil {
            settings = window(
                title: String(localized: "설정", bundle: .wattMac),
                size: NSSize(width: 738, height: 552), minimum: NSSize(width: 674, height: 400),
                content: SettingsView(model: model, prefs: model.prefs)
            )
        }
        present(settings)
    }

    private func window(
        title: String, size: NSSize, minimum: NSSize, unified: Bool = false, content: some View
    ) -> NSWindow {
        let style: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: style, backing: .buffered, defer: false
        )
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        if unified {
            window.toolbarStyle = .unified
            window.toolbar = NSToolbar()
        } else {
            window.isMovableByWindowBackground = true
        }
        window.title = title
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: content)
        window.contentMinSize = minimum
        window.center()
        window.delegate = self
        return window
    }

    private func present(_ window: NSWindow?) {
        popover.performClose(nil)
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        updateVisibility()
    }

    func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? NSWindow else { return }
        if closing === dashboard { dashboard = nil }
        if closing === settings { settings = nil }
        updateVisibility()
    }

    func windowDidChangeOcclusionState(_: Notification) {
        updateVisibility()
    }
}
