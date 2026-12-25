extension Reading {
    var health: Double? {
        guard let fullMAh, let designMAh, fullMAh > 0, designMAh > 0 else { return nil }
        return Double(fullMAh) * 100 / Double(designMAh)
    }

    private var chipParts: Double? {
        // A stalled CPU counter must not turn the GPU alone into a chip total.
        guard let cpu, cpu > 0 else { return nil }
        return cpu + (gpu ?? 0) + (ane ?? 0) + (memory ?? 0) + (dcs ?? 0)
    }

    var chipRemainder: Double? {
        // An aggregate already includes its components. Never assign a missing
        // component or an inconsistent package sample to the difference.
        guard let system, let packageWatts, let chipParts,
              gpu != nil, ane != nil, memory != nil, dcs != nil,
              packageWatts >= chipParts, packageWatts + (display ?? 0) + (usb ?? 0) <= system
        else { return nil }
        return packageWatts - chipParts
    }

    var soc: Double? { chipRemainder == nil ? chipParts : packageWatts }

    var other: Double? {
        guard let system else { return nil }
        let assigned = (soc ?? 0) + (display ?? 0) + (usb ?? 0)
        // Ignore only overruns that round to zero at the displayed 0.1 W precision.
        guard assigned > 0, assigned < system + 0.05 else { return nil }
        return max(0, system - assigned)
    }
}
