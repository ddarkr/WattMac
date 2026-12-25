import AppKit
import Combine

@MainActor
final class SignificantEnergyController: ObservableObject {
    @Published private(set) var apps: [SignificantEnergyApp]?
    @Published private(set) var loading = true
    @Published private(set) var openFailed = false

    func load() async {
        loading = true
        openFailed = false
        let result = await SignificantEnergyReader.shared.read()
        guard !Task.isCancelled else { return }
        apps = result
        loading = false
    }

    func icon(for app: SignificantEnergyApp) -> NSImage {
        NSWorkspace.shared.icon(forFile: app.url.path)
    }

    func open(_ app: SignificantEnergyApp) {
        Task { openFailed = !(await openEnergyTab(for: app)) }
    }

    private func openEnergyTab(for app: SignificantEnergyApp) async -> Bool {
        let workspace = NSWorkspace.shared
        guard let monitor = workspace.urlForApplication(withBundleIdentifier: "com.apple.ActivityMonitor")
        else { return false }
        let event = NSAppleEventDescriptor(
            eventClass: AEEventClass(kCoreEventClass), eventID: AEEventID(kAEReopenApplication),
            targetDescriptor: .null(), returnID: AEReturnID(kAutoGenerateReturnID),
            transactionID: AETransactionID(kAnyTransactionID)
        )
        // Activity Monitor accepts a tab and selection in the reopen event's 'dits' parameter.
        event.setParam(.init(string: "openTab:Power;bundle-id:\(app.id)"), forKeyword: 0x64697473)
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.appleEvent = event
        return (try? await workspace.openApplication(at: monitor, configuration: configuration)) != nil
    }
}
