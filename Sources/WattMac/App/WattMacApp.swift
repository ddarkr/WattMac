import AppKit

@main
@MainActor
enum WattMacApp {
    static func main() {
        if CommandLine.arguments.dropFirst().first == "--power-mode-daemon" {
            PowerModeDaemon.run()
        } else {
            let app = NSApplication.shared
            app.setActivationPolicy(.accessory)
            let delegate = AppDelegate()
            app.delegate = delegate
            withExtendedLifetime(delegate) { app.run() }
        }
    }
}
