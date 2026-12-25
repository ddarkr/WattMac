import Combine
import Foundation

@MainActor
final class MonitorController: ObservableObject {
    let prefs: Preferences
    @Published private(set) var reading = Reading()
    @Published private(set) var recent: [PowerPoint] = []
    @Published private(set) var points: [PowerPoint] = []
    @Published private(set) var stats = PowerStats(points: [])
    @Published var errorMessage: String?
    @Published var period: Period = .fifteen {
        didSet {
            guard oldValue != period else { return }
            resetSelection()
            refresh(force: true)
        }
    }

    private let sampler = Sampler()
    private let historyController = HistoryController()
    private var state: SamplingState
    private var intervalObserver: AnyCancellable?
    private var nextSample: Task<Void, Never>?
    private var lastSample: ContinuousClock.Instant?
    private var lastInterval: Double?
    private var sleepStart: Date?
    private var needsReset = false
    private var clearing = false

    init(prefs: Preferences) {
        self.prefs = prefs
        state = SamplingState(menuInterval: prefs.interval)
    }

    func start() {
        intervalObserver = prefs.$interval.removeDuplicates().sink { [weak self] interval in
            self?.state.menuInterval = interval
            self?.schedule()
        }
    }

    func stop() {
        intervalObserver = nil
        nextSample?.cancel()
        historyController.cancel()
    }

    func setVisibility(dashboard: Bool, popover: Bool, screenOff: Bool, sleeping: Bool) {
        let previous = state
        state = SamplingState(
            menuInterval: state.menuInterval, dashboard: dashboard, popover: popover,
            screenOff: screenOff, sleeping: sleeping
        )
        guard state != previous else { return }
        if sleeping && !previous.sleeping {
            sleepStart = Date()
            needsReset = true
            lastSample = nil
            reading = Reading()
            recent = []
            resetSelection()
        }
        if previous.screenOff && !screenOff { lastInterval = 1 }
        schedule()
        refresh(force: true)
    }

    private func schedule() {
        nextSample?.cancel()
        guard !clearing,
              let deadline = state.deadline(after: lastSample, previousInterval: lastInterval, now: .now)
        else { return }
        nextSample = Task { [weak self] in
            do {
                try await Task.sleep(until: deadline, clock: .continuous)
            } catch { return }
            guard !Task.isCancelled else { return }
            await self?.sample()
        }
    }

    private func sample() async {
        guard let interval = state.interval else { return }
        let started = ContinuousClock.now
        let (value, display) = await sampler.sample(
            reset: needsReset, includeApps: state.includeApps, interval: interval
        )
        guard !Task.isCancelled else { return }
        needsReset = false
        lastInterval = interval
        lastSample = started
        reading = state.dashboard || state.popover ? display : value
        do {
            let history = try await sampler.history()
            try Task.checkCancellation()
            if let sleepStart {
                try await history.record(
                    Reading(date: sleepStart), interval: interval, retentionDays: prefs.retentionDays
                )
                if self.sleepStart == sleepStart { self.sleepStart = nil }
                try Task.checkCancellation()
            }
            try await history.record(value, interval: interval, retentionDays: prefs.retentionDays)
            guard !Task.isCancelled else { return }
            refresh(force: false)
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = String(
                localized: "전력 기록을 저장하지 못했습니다. \(error.localizedDescription)", bundle: .wattMac
            )
        }
        schedule()
    }

    private func resetSelection() {
        points = []
        stats = PowerStats(points: [])
        historyController.resetSelection()
    }

    private func refresh(force: Bool) {
        guard !clearing else { return }
        historyController.refresh(from: sampler, state: state, period: period, force: force) { [self] update in
            switch update {
            case .recent(let values):
                recent = values
            case .selection(let values, let summary):
                points = values
                stats = summary
            case .failure(let error):
                errorMessage = String(
                    localized: "전력 기록을 불러오지 못했습니다. \(error.localizedDescription)", bundle: .wattMac
                )
            }
        }
    }

    func clearHistory() {
        guard !clearing else { return }
        clearing = true
        nextSample?.cancel()
        historyController.cancel()
        Task {
            do {
                try await sampler.history().clear()
                recent = []
                resetSelection()
            } catch {
                errorMessage = String(
                    localized: "기록을 삭제하지 못했습니다. \(error.localizedDescription)", bundle: .wattMac
                )
            }
            clearing = false
            schedule()
            refresh(force: true)
        }
    }

    func retentionChanged() {
        Task {
            do {
                let history = try await sampler.history()
                try await history.prune(retentionDays: prefs.retentionDays)
                refresh(force: true)
            } catch {
                errorMessage = String(
                    localized: "보관 기간을 적용하지 못했습니다. \(error.localizedDescription)", bundle: .wattMac
                )
            }
        }
    }

    func export(to url: URL) {
        Task {
            do {
                try await sampler.history().export(to: url)
            } catch {
                errorMessage = String(
                    localized: "기록을 내보내지 못했습니다. \(error.localizedDescription)", bundle: .wattMac
                )
            }
        }
    }
}
