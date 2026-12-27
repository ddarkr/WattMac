import AppKit

@main
@MainActor
enum WattMacApp {
    static func main() {
        switch CommandLine.arguments.dropFirst().first {
        case "--power-mode-daemon":
            PowerModeDaemon.run()
        case UpdateRelaunch.argument:
            UpdateRelaunch.run()
        default:
            guard UpdateRelaunch.claimInstance() else { return }
            let app = NSApplication.shared
            app.setActivationPolicy(.accessory)
            let delegate = AppDelegate()
            app.delegate = delegate
            withExtendedLifetime(delegate) { app.run() }
        }
    }
}
