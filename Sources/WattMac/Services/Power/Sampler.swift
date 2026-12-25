actor Sampler {
    private lazy var power = PowerReader()
    private lazy var energy = EnergyReader()
    private var store: History?
    private var previous: Reading?

    func history() throws -> History {
        if let store { return store }
        let history = try History()
        store = history
        return history
    }

    func sample(reset: Bool, includeApps: Bool, interval: Double) -> (raw: Reading, display: Reading) {
        if reset {
            power.reset()
            energy.reset()
            previous = nil
        }
        var value = power.read()
        let last = previous
        previous = value
        energy.update(&value, includeApps: includeApps)
        return (value, value.intervalReading(since: last, interval: interval))
    }
}
