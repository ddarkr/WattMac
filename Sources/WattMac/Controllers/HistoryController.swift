import Foundation

@MainActor
final class HistoryController {
    enum Update {
        case recent([PowerPoint])
        case selection([PowerPoint], PowerStats)
        case failure(Error)
    }

    private var query: Task<Void, Never>?
    private var lastSelection: Date?

    func cancel() {
        query?.cancel()
        query = nil
    }

    func resetSelection() {
        lastSelection = nil
    }

    func refresh(
        from sampler: Sampler, state: SamplingState, period: Period, force: Bool,
        publish: @escaping (Update) -> Void
    ) {
        if force { cancel() }
        guard query == nil, !state.sleeping, !state.screenOff, state.dashboard || state.popover else { return }
        let now = Date()
        let longRange = period == .day || period == .week || period == .month
        let due = lastSelection.map { now.timeIntervalSince($0) >= 30 } ?? true
        let loadSelection = state.dashboard && (force || !longRange || due)
        let loadRecent = state.popover || (loadSelection && period == .fifteen)
        guard loadSelection || loadRecent else { return }
        query = Task {
            defer { if !Task.isCancelled { query = nil } }
            do {
                let history = try await sampler.history()
                try Task.checkCancellation()
                var recent: [PowerPoint] = []
                if loadRecent {
                    recent = try await history.points(since: Period.fifteen.start(at: now), until: now)
                    try Task.checkCancellation()
                    publish(.recent(recent))
                }
                guard loadSelection else { return }
                let start = period.start(at: now)
                let values = if period == .fifteen {
                    recent
                } else {
                    try await history.points(since: start, until: now)
                }
                try Task.checkCancellation()
                let summary = try await history.stats(since: start, until: now)
                try Task.checkCancellation()
                publish(.selection(values, summary))
                lastSelection = now
            } catch {
                guard !Task.isCancelled else { return }
                publish(.failure(error))
            }
        }
    }
}
