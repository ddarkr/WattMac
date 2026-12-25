import Combine

@MainActor
final class ChargeLimitController: ObservableObject {
    @Published private(set) var state: ChargeLimit.State = .unsupported
    @Published var position = 0.0
    @Published private(set) var busy = true
    @Published private(set) var failed = false
    @Published private(set) var overrideFailed = false

    private let service: ChargeLimit
    private var editing = false

    init(service: ChargeLimit) {
        self.service = service
    }

    func reloadIfIdle() {
        guard !busy, !editing else { return }
        busy = true
        Task { await refresh() }
    }

    func chargeToFull() {
        busy = true
        Task {
            overrideFailed = !(await service.chargeToFull(state.policy))
            await refresh()
        }
    }

    func editingChanged(_ active: Bool) {
        editing = active
        if !active { applySelection() }
    }

    func applySelection() {
        guard !busy, !editing, case let .ready(levels, current, _) = state else { return }
        let selected = levels[Int(position)]
        guard selected != current else { return }
        overrideFailed = false
        busy = true
        Task { await refresh(target: selected) }
    }

    func refresh(target: Int? = nil) async {
        busy = true
        let result = await service.update(to: target)
        if case let .ready(levels, current, _) = result, let index = levels.firstIndex(of: current) {
            position = Double(index)
            failed = target != nil && current != target
        }
        state = result
        busy = false
    }
}
