import SwiftUI

struct FlowMetric {
    let title: String
    let symbol: String
    let color: Color
    let value: Double?
    var estimated = false
    var signed = false
    var detail: String?

    @MainActor var caption: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
            Text(title)
        }
        .font(.system(size: 14, weight: .semibold))
        .lineLimit(1)
    }

    @MainActor func amount(size: CGFloat, unit: CGFloat, tinted: Bool = false) -> some View {
        let prefix = estimated ? "≈" : (signed && (value ?? 0) > 0 ? "+" : "")
        let number = value.map { prefix + String(format: "%.1f", $0) } ?? "—"
        let suffix = Text(value == nil ? "" : " W").font(.system(size: unit)).foregroundColor(Ink.muted)
        return Text("\(number)\(suffix)")
            .font(.system(size: size, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(value == nil ? Ink.muted : (tinted ? color : Color.primary))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .modifier(PowerNumberTransition(value: size >= 20 ? value : nil, number: number))
    }
}

private struct PowerNumberTransition: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: Double?
    let number: String

    func body(content: Content) -> some View {
        if let value, !reduceMotion {
            content
                .contentTransition(.numericText(value: value))
                .animation(.easeInOut(duration: 0.3), value: number)
        } else {
            content
        }
    }
}

extension View {
    func flowDescription(_ metric: FlowMetric) -> some View {
        let spoken = metric.value == nil ? "측정값 없음" : (metric.estimated ? "추정 " : "") + watts(metric.value)
        return accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(metric.title))
            .accessibilityValue(Text(spoken))
            .help(metric.detail ?? "\(metric.title): \(spoken)")
    }
}

extension FlowMetric {
    static func adapter(input: Double?, disconnected: Bool, estimated: Bool) -> FlowMetric {
        FlowMetric(
            title: disconnected ? "어댑터 미연결" : "어댑터 입력", symbol: "powerplug.fill",
            color: disconnected ? Ink.muted : Ink.input, value: input, estimated: estimated
        )
    }

    static func mac(_ reading: Reading, measuredGap: Double?) -> FlowMetric {
        FlowMetric(
            title: "Mac 소비 전력", symbol: "laptopcomputer", color: Ink.use,
            value: reading.system, estimated: reading.estimatedSystem,
            detail: measuredGap.map {
                "입력·소비 측정 차이 \(watts($0))\n배터리 충방전을 반영한 공급 전력과 Mac 소비 전력의 차이입니다. "
                    + "센서마다 측정 시점이 다를 수 있습니다."
            }
        )
    }

    static func loads(_ reading: Reading, other: Double?) -> [FlowMetric] {
        let chip = reading.soc
        let partialChip = chip != nil
            && (reading.gpu == nil || reading.ane == nil || reading.memory == nil || reading.dcs == nil)
        let partial = partialChip || chip == nil || reading.display == nil || reading.usb == nil
        return [
            FlowMetric(
                title: partialChip ? "SoC 일부" : "SoC", symbol: "cpu", color: Ink.chip, value: chip,
                detail: reading.chipRemainder == nil
                    ? "CPU, GPU, ANE, DRAM, DCS 중 전력을 확인할 수 있는 항목의 합계"
                    : "칩 전체 전력입니다. 세부 항목과의 차이는 상세 정보의 ‘칩 내부 기타’에서 확인하세요."
            ),
            FlowMetric(title: "내장 화면", symbol: "display", color: Ink.display, value: reading.display),
            FlowMetric(title: "USB", symbol: "cable.connector", color: Ink.usb, value: reading.usb),
            FlowMetric(
                title: partial ? "미분류" : "기타", symbol: "square.grid.2x2", color: Ink.other,
                value: other, estimated: true, detail: PowerFlow.residualNote
            )
        ]
    }

    static func battery(_ value: Double?, percent: Double?) -> FlowMetric {
        if let value, value > 0 {
            return FlowMetric(
                title: "배터리 충전", symbol: "battery.100percent.bolt", color: Ink.charge, value: value, signed: true
            )
        }
        let symbol = percent.map { "battery.\(Int(($0 / 25).rounded()) * 25)percent" } ?? "bolt"
        if let value, value < 0 {
            return FlowMetric(title: "배터리 방전", symbol: symbol, color: Ink.drain, value: value)
        }
        return FlowMetric(title: value == nil ? "배터리" : "배터리 대기", symbol: symbol, color: Ink.muted, value: value)
    }
}
