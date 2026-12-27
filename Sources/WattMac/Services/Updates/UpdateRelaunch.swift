import AppKit
import Security

@MainActor
enum UpdateRelaunch {
    static let argument = "--wattmac-update"
    private static let ticketKey = "WATTMAC_SWAP"
    private static let launchKey = "WATTMAC_LAUNCH"
    private static let rollbackKey = "WATTMAC_ROLLBACK"
    private static var instance: FileHandle?
    static var didRollBack: Bool { ProcessInfo.processInfo.environment[rollbackKey] == "1" }

    // The old app passes this lock to the helper. It spans termination and the entire rollback window.
    static func claimInstance() -> Bool {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return true }
        instance = try? lock(Bundle.main.bundleURL)
        return instance != nil
    }

    private static func lock(_ app: URL) throws -> FileHandle {
        let path = app.appendingPathComponent("Contents/MacOS/WattMac").path
        let descriptor = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_EXLOCK)
        guard descriptor >= 0 else { throw UpdateSwap.Failure.busy }
        return FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
    }

    private struct Handoff: Codable {
        let ticket: UpdateSwap.Ticket
        let hash: Data
    }

    private static func signature(_ app: URL, verify: Bool) throws -> Data {
        var code: SecStaticCode?
        var info: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures | kSecCSCheckNestedCode)
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              !verify || SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess,
              SecCodeCopySigningInformation(code, [], &info) == errSecSuccess,
              let fields = info as? [String: Any], let hash = fields[kSecCodeInfoUnique as String] as? Data
        else { throw UpdateSwap.Failure.handoff }
        return hash
    }

    static func start(stagedApp: URL) throws {
        guard geteuid() != 0, geteuid() == getuid(), let instance, let executable = Bundle.main.executableURL
        else { throw UpdateSwap.Failure.handoff }
        let swap = try UpdateSwap(installed: Bundle.main.bundleURL, staged: stagedApp)
        let handoff = try Handoff(ticket: swap.ticket, hash: signature(stagedApp, verify: false))
        let helper = Process()
        helper.executableURL = executable
        helper.arguments = [argument]
        helper.environment = [ticketKey: try JSONEncoder().encode(handoff).base64EncodedString()]
        helper.standardInput = instance
        let ready = Pipe()
        helper.standardOutput = ready
        try helper.run()
        let reader = ready.fileHandleForReading
        var event = pollfd(fd: reader.fileDescriptor, events: Int16(POLLIN), revents: 0)
        guard poll(&event, 1, 5000) == 1, try reader.read(upToCount: 1) == Data([1]) else {
            if helper.isRunning { _ = kill(helper.processIdentifier, SIGTERM) }
            throw UpdateSwap.Failure.handoff
        }
    }

    private static func isParentApp(_ parent: pid_t) -> Bool {
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        var origin = stat()
        var inherited = stat()
        var binary = stat()
        guard let executable = Bundle.main.executableURL,
              proc_pidpath(parent, &path, UInt32(path.count)) > 0,
              stat(path, &origin) == 0,
              fstat(STDIN_FILENO, &inherited) == 0, stat(executable.path, &binary) == 0,
              inherited.st_dev == binary.st_dev, inherited.st_ino == binary.st_ino,
              origin.st_dev == binary.st_dev, origin.st_ino == binary.st_ino else { return false }
        return flock(STDIN_FILENO, LOCK_EX | LOCK_NB) == 0
    }

    // Bundle paths can use different aliases in the GUI and helper. Anchor both to the locked file.
    static func installedApp(executable: Int32) throws -> URL {
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        guard fcntl(executable, F_GETPATH, &path) == 0 else { throw UpdateSwap.Failure.handoff }
        var app = URL(fileURLWithFileSystemRepresentation: path, isDirectory: false, relativeTo: nil)
        for component in ["WattMac", "MacOS", "Contents"] {
            guard app.lastPathComponent == component else { throw UpdateSwap.Failure.handoff }
            app.deleteLastPathComponent()
        }
        guard app.pathExtension == "app" else { throw UpdateSwap.Failure.handoff }
        let current = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW_ANY)
        guard current >= 0 else { throw UpdateSwap.Failure.handoff }
        defer { close(current) }
        var info = stat()
        guard fstat(executable, &info) == 0, info.st_mode & mode_t(S_IFMT) == mode_t(S_IFREG),
              let identity = try? UpdateSwap.Identity(current, privateOnly: false),
              identity.device == info.st_dev, identity.inode == info.st_ino
        else { throw UpdateSwap.Failure.handoff }
        return app
    }

    static func run() -> Never {
        let parent = getppid()
        guard geteuid() != 0, geteuid() == getuid(), parent > 1, isParentApp(parent),
              CommandLine.arguments.count == 2, let value = ProcessInfo.processInfo.environment[ticketKey],
              let data = Data(base64Encoded: value), let handoff = try? JSONDecoder().decode(Handoff.self, from: data),
              let app = try? installedApp(executable: STDIN_FILENO)
        else { exit(EXIT_FAILURE) }
        let directory = UpdateSwap.directory(for: handoff.ticket.id, beside: app)
        let staged = directory.appendingPathComponent("WattMac.app", isDirectory: true)
        guard let swap = try? UpdateSwap(installed: app, staged: staged), swap.ticket == handoff.ticket,
              (try? FileHandle.standardOutput.write(contentsOf: Data([1]))) != nil else { exit(EXIT_FAILURE) }
        Task<Void, Never> {
            do {
                while getppid() == parent { try await Task.sleep(for: .milliseconds(100)) }
            } catch {
                exit(EXIT_FAILURE)
            }
            await install(swap, hash: handoff.hash)
            exit(EXIT_SUCCESS)
        }
        RunLoop.main.run()
        exit(EXIT_FAILURE)
    }

    private static func install(_ swap: UpdateSwap, hash: Data) async {
        do {
            guard try signature(swap.staged, verify: true) == hash else { throw UpdateSwap.Failure.changed }
            try swap.exchange()
        } catch {
            try? swap.discardStaged(swapped: false)
            await reopen(swap)
            return
        }
        if await launchAndObserve(swap) {
            try? swap.discardStaged(swapped: true)
            return
        }
        // Never replace a still-running build, or discard the backup if restoration fails.
        do {
            let failed = try lock(swap.installed)
            try withExtendedLifetime(failed) { try swap.exchange(restoring: true) }
        } catch { return }
        try? swap.discardStaged(swapped: false)
        await reopen(swap)
    }

    private static func reopen(_ swap: UpdateSwap) async {
        guard (try? UpdateSwap.Identity(swap.installed)) == swap.ticket.old else { return }
        close(STDIN_FILENO)
        _ = await launch(swap.installed, environment: [rollbackKey: "1"])
    }

    private static func launch(_ app: URL, environment: [String: String]) async -> NSRunningApplication? {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        config.createsNewApplicationInstance = true
        config.promptsUserIfNeeded = false
        config.environment = environment
        return try? await NSWorkspace.shared.openApplication(at: app, configuration: config)
    }

    private static func marker(id: UUID, app: URL, pid: pid_t) -> URL {
        UpdateSwap.directory(for: id, beside: app).appendingPathComponent("ready-\(pid)")
    }

    static func didLaunch() {
        guard let value = ProcessInfo.processInfo.environment[launchKey], let id = UUID(uuidString: value),
              let instance, let app = try? installedApp(executable: instance.fileDescriptor)
        else { return }
        let url = marker(id: id, app: app, pid: getpid())
        guard (try? UpdateSwap.Identity(url.deletingLastPathComponent(), privateOnly: true)) != nil else { return }
        let descriptor = open(url.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW_ANY, 0o600)
        if descriptor >= 0 { close(descriptor) }
    }

    private static func launchAndObserve(_ swap: UpdateSwap) async -> Bool {
        let id = swap.ticket.id
        guard let app = await launch(swap.installed, environment: [launchKey: id.uuidString]) else { return false }
        let url = marker(id: id, app: swap.installed, pid: app.processIdentifier)
        defer { swap.removeMarker(pid: app.processIdentifier) }
        for _ in 0 ..< 300 {
            if app.isTerminated { return false }
            if FileManager.default.fileExists(atPath: url.path) {
                try? await Task.sleep(for: .seconds(3))
                return !app.isTerminated
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        if !app.isTerminated, app.bundleURL?.path == swap.installed.path { _ = app.forceTerminate() }
        for _ in 0 ..< 50 where !app.isTerminated { try? await Task.sleep(for: .milliseconds(100)) }
        return false
    }
}
