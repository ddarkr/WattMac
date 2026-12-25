import Foundation

enum PowerModeService {
    static func read(connected: Bool) -> PowerModeSettings? {
        guard let custom = pmset(["-g", "custom"]), let capabilities = pmset(["-g", "cap"]) else { return nil }
        return PowerModeSettings(connected: connected, custom: custom, capabilities: capabilities)
    }

    static func apply(_ mode: PowerMode, connected: Bool) -> Bool {
        guard let arguments = read(connected: connected)?.arguments(for: mode) else { return false }
        return pmset(arguments) != nil
    }

    private static func pmset(_ arguments: [String]) -> String? {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = arguments
        process.standardOutput = output
        do { try process.run() } catch { return nil }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
