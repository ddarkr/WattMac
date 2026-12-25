import AppKit
import Combine
import SwiftUI

@MainActor
final class MenuBarController: NSObject, NSPopoverDelegate {
    private let model: MonitorController
    private let popover: NSPopover
    private let windows: WindowController
    private let updateVisibility: () -> Void
    private var outsideClickMonitor: Any?
    private var localClickMonitor: Any?
    private lazy var status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var statusObserver: AnyCancellable?

    init(
        model: MonitorController, popover: NSPopover, windows: WindowController,
        updateVisibility: @escaping () -> Void
    ) {
        self.model = model
        self.popover = popover
        self.windows = windows
        self.updateVisibility = updateVisibility
    }

    func install() {
        popover.behavior = .transient
        popover.delegate = self
        let bar = NSMenu()
        bar.addItem(withTitle: "WattMac", action: nil, keyEquivalent: "").submenu = commands()
        NSApp.mainMenu = bar
        guard let button = status.button else { return }
        button.setAccessibilityIdentifier("powerStatus")
        button.target = self
        button.action = #selector(statusClicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusObserver = model.prefs.$menuItems
            .combineLatest(model.prefs.$menuStyles, model.$reading)
            .sink { metrics, styles, reading in
                let display = MenuDisplay(items: metrics, styles: styles, reading: reading)
                button.image = display.image
                button.toolTip = display.labels.joined(separator: "\n")
                button.setAccessibilityLabel("WattMac, " + display.labels.joined(separator: ", "))
            }
    }

    private func commands() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(
            withTitle: String(localized: "대시보드 열기", bundle: .wattMac),
            action: #selector(WindowController.openDashboard), keyEquivalent: "d"
        ).target = windows
        menu.addItem(
            withTitle: String(localized: "설정…", bundle: .wattMac),
            action: #selector(WindowController.openSettings), keyEquivalent: ","
        ).target = windows
        menu.addItem(.separator())
        menu.addItem(
            withTitle: String(localized: "윈도우 닫기", bundle: .wattMac),
            action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"
        )
        menu.addItem(
            withTitle: String(localized: "WattMac 종료", bundle: .wattMac),
            action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"
        ).target = NSApp
        return menu
    }

    @objc private func statusClicked(_ button: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            popover.performClose(nil)
            commands().popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY), in: button)
        } else if popover.isShown {
            popover.performClose(nil)
        } else {
            let screen = button.window?.screen ?? NSScreen.main
            let height = (screen?.visibleFrame.height ?? 800) - 32
            let content = PopoverView(
                model: model, prefs: model.prefs,
                dashboard: { [weak windows] in windows?.openDashboard() },
                settings: { [weak windows] in windows?.openSettings() }
            )
            let root = PopoverViewport(content: content, maxHeight: height)
            let controller = NSHostingController(rootView: root)
            controller.sizingOptions = [.preferredContentSize]
            popover.contentViewController = controller
            popover.contentSize = controller.sizeThatFits(in: NSSize(width: PopoverView.width, height: height))
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            updateVisibility()
        }
    }

    func popoverWillShow(_: Notification) {
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
            self?.popover.performClose(nil)
        }
        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
            if let self, event.window !== popover.contentViewController?.view.window,
               event.window !== status.button?.window {
                popover.performClose(nil)
            }
            return event
        }
    }

    func popoverDidClose(_: Notification) {
        if let outsideClickMonitor { NSEvent.removeMonitor(outsideClickMonitor) }
        if let localClickMonitor { NSEvent.removeMonitor(localClickMonitor) }
        outsideClickMonitor = nil
        localClickMonitor = nil
        popover.contentViewController = nil
        updateVisibility()
    }
}
