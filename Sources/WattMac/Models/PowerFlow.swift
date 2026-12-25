import Foundation

struct PowerFlow {
    static let residualNote = String(
        localized: """
        Mac 소비 전력에서 측정한 부품 전력을 뺀 값입니다. \
        측정하지 못한 부품의 전력과 센서별 측정 시차가 반영될 수 있습니다.
        """,
        bundle: .wattMac
    )

    let adapter: FlowMetric
    let battery: FlowMetric
    let mac: FlowMetric
    let loads: [FlowMetric]
    let feed: CGFloat
    let charge: CGFloat
    let drain: CGFloat
    let outputMessage: String?
    let measuredGap: Double?

    var supply: CGFloat { feed + drain }
    var demand: CGFloat { CGFloat(mac.value ?? 0) }
    var peak: CGFloat { max(demand, supply + charge) }
    var inputMessage: String? {
        if mac.value == nil { return String(localized: "Mac 소비 전력을 확인할 수 없습니다", bundle: .wattMac) }
        if supply + charge > 0 { return nil }
        return demand > 0
            ? String(localized: "공급 전력을 확인할 수 없습니다", bundle: .wattMac)
            : String(localized: "공급 중인 전력이 없습니다", bundle: .wattMac)
    }

    init(_ reading: Reading) {
        let disconnected = reading.connected == false
        let input = disconnected ? nil : reading.input
        let batteryWatts = reading.battery ?? 0
        adapter = .adapter(input: input, disconnected: disconnected, estimated: reading.estimatedInput)
        battery = .battery(reading.battery, percent: reading.percent)

        // Keep the measured supply and consumption independent, even when sensors disagree.
        let available = CGFloat(input ?? 0)
        charge = batteryWatts > 0 && batteryWatts <= available ? CGFloat(batteryWatts) : 0
        drain = max(0, -CGFloat(batteryWatts))
        feed = reading.battery == nil ? 0 : max(0, available - CGFloat(max(0, batteryWatts)))

        // Compare net supply only when every active source was measured independently.
        if let system = reading.system, !reading.estimatedSystem, reading.battery != nil,
           disconnected || (input != nil && !reading.estimatedInput), batteryWatts <= available {
            let net = Double(feed + drain)
            let gap = abs(net - system)
            measuredGap = gap >= max(1, 0.1 * max(net, system)) ? gap : nil
        } else {
            measuredGap = nil
        }
        mac = .mac(reading, measuredGap: measuredGap)

        let other = reading.other
        loads = FlowMetric.loads(reading, other: other)
        if reading.system == nil || !loads.contains(where: { ($0.value ?? 0) > 0 }) {
            outputMessage = String(localized: "부품별 전력 분배를 확인할 수 없습니다", bundle: .wattMac)
        } else if other == nil {
            outputMessage = String(localized: "부품별 합계가 전체 전력보다 큽니다", bundle: .wattMac)
        } else {
            outputMessage = nil
        }
    }
}
