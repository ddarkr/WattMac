import Combine
import ServiceManagement

@MainActor
final class PowerModeController: ObservableObject {
    let connected: Bool?
    let powerChanges = NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)
    @Published private(set) var settings: PowerModeSettings?
    @Published private(set) var busy = true
    @Published private(set) var repair = false
    @Published private(set) var error: String?
    @Published private var status: SMAppService.Status = .notFound

    init(connected: Bool?) {
        self.connected = connected
    }

    var canApply: Bool { !busy && status == .enabled && !repair }
    var requiresApproval: Bool { status == .requiresApproval }
    var needsRegistration: Bool { status == .notRegistered || status == .notFound || repair }

    private var service: SMAppService {
        SMAppService.daemon(plistName: PowerModeDaemon.name + ".plist")
    }

    func openPermissions() {
        SMAppService.openSystemSettingsLoginItems()
    }

    func register() {
        let daemon = service
        error = nil
        do {
            if repair && daemon.status == .enabled { try daemon.unregister() }
            try daemon.register()
        } catch {
            if daemon.status != .requiresApproval {
                self.error = daemon.status == .notFound
                    ? String(
                        localized: "도우미를 찾지 못했습니다. 응용 프로그램 폴더에 앱을 설치한 뒤 다시 시도하세요.",
                        bundle: .wattMac
                    )
                    : String(localized: "도우미 등록 실패: \(error.localizedDescription)", bundle: .wattMac)
            }
        }
        status = daemon.status
        repair = false
        if requiresApproval { openPermissions() }
    }

    func apply(_ mode: PowerMode) {
        guard let connected, !busy, mode != settings?.current else { return }
        busy = true
        error = nil
        Task {
            let applied = await PowerModeDaemon.request(mode, connected: connected)
            await refresh()
            if applied == nil && status == .enabled {
                repair = true
                error = String(localized: "도우미에 연결할 수 없습니다. 다시 등록하세요.", bundle: .wattMac)
            } else if applied != true || settings?.current != mode {
                error = String(localized: "\(mode.title) 모드가 적용됐는지 확인할 수 없습니다.", bundle: .wattMac)
            }
        }
    }

    func reload() {
        if !busy { Task { await refresh() } }
    }

    func refresh() async {
        guard let connected else { return }
        busy = true
        let result = await Task.detached { PowerModeService.read(connected: connected) }.value
        guard !Task.isCancelled else { return }
        status = service.status
        settings = result
        error = result == nil ? String(localized: "현재 전원의 에너지 모드를 읽을 수 없습니다.", bundle: .wattMac) : nil
        busy = false
    }
}
