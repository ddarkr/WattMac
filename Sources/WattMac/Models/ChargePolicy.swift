enum ChargePolicy: Equatable, Sendable {
    case normal, manual(Int), optimized, temporary

    func canChargeToFull(_ reading: Reading) -> Bool {
        guard reading.connected == true, reading.fullyCharged != true, let percent = reading.percent,
              percent < 100 else { return false }
        switch self {
        case .manual: return true
        case .optimized: return reading.isCharging != true
        case .normal, .temporary: return false
        }
    }

    func status(_ reading: Reading) -> String {
        guard reading.connected == true else { return reading.batteryStatus }
        // The system charging flag can lag behind the power shown in the flow diagram.
        if let watts = reading.battery, watts < 0 { return reading.batteryStatus }
        if reading.fullyCharged == true || reading.percent == 100 { return "완전히 충전됨" }
        let charging = reading.battery.map { $0 > 0 } ?? (reading.isCharging == true)
        switch self {
        case .manual(let limit):
            if charging { return "\(limit)%까지 충전 중" }
            if let percent = reading.percent, percent >= Double(limit - 5) { return "\(limit)% 한도까지 충전됨" }
        case .optimized where !charging: return "충전 대기 중"
        case .temporary: return "충전 한도 일시 해제"
        default: break
        }
        return charging ? "충전 중" : "충전 중이 아님"
    }
}
