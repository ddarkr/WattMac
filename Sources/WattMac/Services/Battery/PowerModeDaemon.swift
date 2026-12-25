import Foundation
import Security

@objc private protocol PowerModeRequest {
    func setMode(_ value: Int, connected: Bool, reply: @escaping (Bool) -> Void)
}

// The app and launchd run the same hardened executable, with different entry arguments.
// Pin both XPC peers to this exact signed build, even for local ad-hoc signatures.
final class PowerModeDaemon: NSObject, NSXPCListenerDelegate, PowerModeRequest {
    static let name = "app.doda.PowerMonitor.PowerMode"
    private let lock = NSLock()

    private static func requirement() -> String? {
        var code: SecCode?
        var disk: SecStaticCode?
        var info: CFDictionary?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecCodeCheckValidity(code, [], nil) == errSecSuccess,
              SecCodeCopyStaticCode(code, [], &disk) == errSecSuccess, let disk,
              SecCodeCopySigningInformation(disk, [], &info) == errSecSuccess,
              let fields = info as? [String: Any],
              let hash = fields[kSecCodeInfoUnique as String] as? Data, hash.count == 20 else { return nil }
        let hex = hash.map { String(format: "%02x", $0) }.joined()
        let text = "cdhash H\"\(hex)\""
        var exact: SecRequirement?
        guard SecRequirementCreateWithString(text as CFString, [], &exact) == errSecSuccess, let exact,
              SecCodeCheckValidity(code, [], exact) == errSecSuccess else { return nil }
        return text
    }

    static func run() -> Never {
        guard geteuid() == 0, let requirement = requirement() else { exit(EXIT_FAILURE) }
        let listener = NSXPCListener(machServiceName: name)
        listener.setConnectionCodeSigningRequirement(requirement)
        let delegate = PowerModeDaemon()
        listener.delegate = delegate
        listener.activate()
        return withExtendedLifetime((listener, delegate)) { dispatchMain() }
    }

    func listener(_: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        guard Self.activeUser(connection) else { return false }
        connection.exportedInterface = NSXPCInterface(with: PowerModeRequest.self)
        connection.exportedObject = self
        connection.activate()
        return true
    }

    private static func activeUser(_ connection: NSXPCConnection) -> Bool {
        var console = stat()
        return stat("/dev/console", &console) == 0 && console.st_uid != 0
            && console.st_uid == connection.effectiveUserIdentifier
    }

    func setMode(_ value: Int, connected: Bool, reply: @escaping (Bool) -> Void) {
        lock.lock()
        defer { lock.unlock() }
        guard let mode = PowerMode(rawValue: value), let connection = NSXPCConnection.current(),
              Self.activeUser(connection) else {
            reply(false)
            return
        }
        reply(PowerModeService.apply(mode, connected: connected))
    }

    // nil means that the signed service could not be reached, not that pmset rejected the change.
    static func request(_ mode: PowerMode, connected: Bool) async -> Bool? {
        guard let requirement = requirement() else { return nil }
        let connection = NSXPCConnection(machServiceName: name, options: .privileged)
        connection.setCodeSigningRequirement(requirement)
        connection.remoteObjectInterface = NSXPCInterface(with: PowerModeRequest.self)
        connection.activate()
        defer { connection.invalidate() }
        return await withCheckedContinuation { continuation in
            let proxy = connection.remoteObjectProxyWithErrorHandler { _ in continuation.resume(returning: nil) }
            guard let service = proxy as? PowerModeRequest else {
                continuation.resume(returning: nil)
                return
            }
            service.setMode(mode.rawValue, connected: connected) { continuation.resume(returning: $0) }
        }
    }
}
