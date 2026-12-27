import AppKit
import Combine

enum UpdateStatus: Equatable {
    case idle, checking, current, downloading, installing, checkFailed, installFailed, rolledBack
}

@MainActor
final class UpdateController: ObservableObject {
    static let shared = UpdateController(
        defaults: .standard,
        currentVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
        publicKey: bundledKey,
        didRollBack: UpdateRelaunch.didRollBack
    )

    private static var bundledKey: String? {
        #if DEBUG
            return nil
        #else
            guard Bundle.main.bundleURL.pathExtension == "app" else { return nil }
            return Bundle.main.object(forInfoDictionaryKey: "WattMacUpdatePublicKey") as? String
        #endif
    }

    struct Actions {
        var now: () -> Date = { Date() }
        var latest: @MainActor (String) async throws -> UpdateRelease? = {
            try await UpdateService.latest(currentVersion: $0)
        }
        var download: @MainActor (UpdateRelease, String) async throws -> URL = {
            try await UpdateService.download($0, publicKey: $1)
        }
        var prepare: @Sendable (URL, UpdateRelease) throws -> URL = {
            try UpdateInstaller.prepare(archive: $0, release: $1, currentApp: Bundle.main.bundleURL)
        }
        var relaunch: @MainActor (URL) throws -> Void = {
            try UpdateRelaunch.start(stagedApp: $0)
            NSApp.terminate(nil)
        }
    }

    @Published var automaticallyChecks: Bool {
        didSet {
            defaults.set(automaticallyChecks, forKey: "automaticallyChecks")
            if !automaticallyChecks, automatic { operation?.cancel() }
            schedule()
        }
    }

    @Published var automaticallyInstalls: Bool {
        didSet {
            defaults.set(automaticallyInstalls, forKey: "automaticallyInstalls")
            if !automaticallyInstalls, automatic, status == .downloading || status == .installing {
                operation?.cancel()
            }
        }
    }

    @Published private(set) var status: UpdateStatus
    @Published private(set) var release: UpdateRelease?
    let currentVersion: String
    var canInstall: Bool { publicKey != nil }

    private let publicKey: String?
    private let defaults: UserDefaults
    private let actions: Actions
    private var started = false
    private var automatic = false
    private var scheduled: Task<Void, Never>?
    private(set) var operation: Task<Void, Never>?

    init(
        defaults: UserDefaults, currentVersion: String, publicKey: String?,
        didRollBack: Bool = false, actions: Actions = Actions()
    ) {
        self.defaults = defaults
        self.currentVersion = currentVersion
        self.publicKey = publicKey.flatMap { Data(base64Encoded: $0)?.count == 32 ? $0 : nil }
        self.actions = actions
        if didRollBack {
            defaults.set(false, forKey: "automaticallyInstalls")
            defaults.set(actions.now(), forKey: "lastUpdateCheck")
        }
        automaticallyChecks = defaults.object(forKey: "automaticallyChecks") as? Bool ?? true
        automaticallyInstalls = defaults.bool(forKey: "automaticallyInstalls")
        status = didRollBack ? .rolledBack : .idle
    }

    func start() {
        guard !started else { return }
        started = true
        schedule()
    }

    private func schedule() {
        scheduled?.cancel()
        guard started, automaticallyChecks, operation == nil, !currentVersion.isEmpty else { return }
        let last = defaults.object(forKey: "lastUpdateCheck") as? Date ?? .distantPast
        let elapsed = actions.now().timeIntervalSince(last)
        let day: TimeInterval = 86400
        guard elapsed >= 0, elapsed < day else {
            check(automatic: true)
            return
        }
        scheduled = Task { [weak self] in
            try? await Task.sleep(for: .seconds(day - elapsed))
            guard !Task.isCancelled else { return }
            self?.schedule()
        }
    }

    deinit {
        scheduled?.cancel()
    }

    func check() {
        check(automatic: false)
    }

    private func check(automatic: Bool) {
        guard operation == nil else { return }
        self.automatic = automatic
        status = .checking
        operation = Task {
            defer { finish() }
            do {
                try Task.checkCancellation()
                defaults.set(actions.now(), forKey: "lastUpdateCheck")
                let latest = try await actions.latest(currentVersion)
                try Task.checkCancellation()
                release = latest
                if automatic, automaticallyChecks, automaticallyInstalls, let latest, let publicKey {
                    status = .downloading
                    await install(latest, key: publicKey)
                } else {
                    status = latest == nil ? .current : .idle
                }
            } catch {
                status = Task.isCancelled ? .idle : .checkFailed
            }
        }
    }

    func install() {
        guard operation == nil, let release, let publicKey else { return }
        automatic = false
        status = .downloading
        operation = Task {
            defer { finish() }
            await install(release, key: publicKey)
        }
    }

    private func stage(_ release: UpdateRelease, key: String) async throws -> URL {
        let archive = try await actions.download(release, key)
        defer { try? FileManager.default.removeItem(at: archive) }
        try Task.checkCancellation()
        status = .installing
        return try await Task.detached { [prepare = actions.prepare] in
            try prepare(archive, release)
        }.value
    }

    private func install(_ release: UpdateRelease, key: String) async {
        do {
            let staged = try await stage(release, key: key)
            do {
                try Task.checkCancellation()
                try actions.relaunch(staged)
            } catch {
                await Task.detached {
                    try? FileManager.default.removeItem(at: staged.deletingLastPathComponent())
                }.value
                throw error
            }
        } catch {
            status = Task.isCancelled ? .idle : .installFailed
        }
    }

    private func finish() {
        operation = nil
        schedule()
    }
}
