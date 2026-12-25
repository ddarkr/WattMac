import SwiftUI

struct FlowMetric {
    let title: String
    var compactTitle: String?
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
        .minimumScaleFactor(0.75)
    }

    @MainActor func amount(size: CGFloat, unit: CGFloat, tinted: Bool = false) -> some View {
        let prefix = estimated ? "≈" : (signed && (value ?? 0) > 0 ? "+" : "")
        let number = value.map { prefix + $0.formatted(.number.precision(.fractionLength(1))) } ?? "—"
        let suffix = Text(value == nil ? "" : " W").font(.system(size: unit)).foregroundColor(Ink.muted)
        return Text("\(number)\(suffix)", bundle: .wattMac)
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
        let spoken: String
        if let value = metric.value {
            spoken = metric.estimated ? String(localized: "추정 \(watts(value))", bundle: .wattMac) : watts(value)
        } else {
            spoken = String(localized: "측정값 없음", bundle: .wattMac)
        }
        return accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(metric.title))
            .accessibilityValue(Text(spoken))
            .help(metric.detail ?? String(localized: "\(metric.title): \(spoken)", bundle: .wattMac))
    }
}

extension FlowMetric {
    static func adapter(input: Double?, disconnected: Bool, estimated: Bool) -> FlowMetric {
        FlowMetric(
            title: disconnected
                ? String(localized: "어댑터 미연결", bundle: .wattMac)
                : String(localized: "어댑터 입력", bundle: .wattMac),
            symbol: "powerplug.fill",
            color: disconnected ? Ink.muted : Ink.input, value: input, estimated: estimated
        )
    }

    static func mac(_ reading: Reading, measuredGap: Double?) -> FlowMetric {
        FlowMetric(
            title: String(localized: "Mac 소비 전력", bundle: .wattMac), symbol: "laptopcomputer", color: Ink.use,
            value: reading.system, estimated: reading.estimatedSystem,
            detail: measuredGap.map {
                String(
                    localized: """
                    입력·소비 측정 차이 \(watts($0))
                    배터리 충방전을 반영한 공급 전력과 Mac 소비 전력의 차이입니다. \
                    센서마다 측정 시점이 다를 수 있습니다.
                    """,
                    bundle: .wattMac
                )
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
                title: partialChip ? String(localized: "SoC 일부", bundle: .wattMac) : "SoC",
                symbol: "cpu", color: Ink.chip, value: chip,
                detail: reading.chipRemainder == nil
                    ? String(
                        localized: "CPU, GPU, ANE, DRAM, DCS 중 전력을 확인할 수 있는 항목의 합계",
                        bundle: .wattMac
                    )
                    : String(
                        localized: """
                        칩 전체 전력입니다. 세부 항목과의 차이는 상세 정보의 ‘칩 내부 기타’에서 확인하세요.
                        """,
                        bundle: .wattMac
                    )
            ),
            FlowMetric(
                title: String(localized: "내장 화면", bundle: .wattMac),
                compactTitle: String(localized: "화면", bundle: .wattMac),
                symbol: "display", color: Ink.display, value: reading.display
            ),
            FlowMetric(title: "USB", symbol: "cable.connector", color: Ink.usb, value: reading.usb),
            FlowMetric(
                title: partial
                    ? String(localized: "미분류", bundle: .wattMac)
                    : String(localized: "기타", bundle: .wattMac),
                symbol: "square.grid.2x2", color: Ink.other,
                value: other, estimated: true, detail: PowerFlow.residualNote
            )
        ]
    }

    static func battery(_ value: Double?, percent: Double?) -> FlowMetric {
        if let value, value > 0 {
            return FlowMetric(
                title: String(localized: "배터리 충전", bundle: .wattMac),
                symbol: "battery.100percent.bolt", color: Ink.charge, value: value, signed: true
            )
        }
        let symbol = percent.map { "battery.\(Int(($0 / 25).rounded()) * 25)percent" } ?? "bolt"
        if let value, value < 0 {
            return FlowMetric(
                title: String(localized: "배터리 방전", bundle: .wattMac),
                symbol: symbol, color: Ink.drain, value: value
            )
        }
        return FlowMetric(
            title: value == nil
                ? String(localized: "배터리", bundle: .wattMac)
                : String(localized: "배터리 대기", bundle: .wattMac),
            symbol: symbol, color: Ink.muted, value: value
        )
    }
}
