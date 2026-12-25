import SwiftUI

struct BatteryIndicator: View {
    let percent: Double?
    let compact: Bool

    var body: some View {
        let text = percent.map { $0.formatted(.number.precision(.fractionLength(0))) + "%" } ?? "—"
        HStack(spacing: 8) {
            if compact { Text(text) }
            if let percent {
                let step = Int((percent / 25).rounded()) * 25
                Image(systemName: "battery.\(step)percent")
                    .font(.title3)
                    .foregroundStyle(compact ? Color.primary : Ink.charge)
            }
            if !compact { Text(text) }
        }
        .font(.headline)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "배터리 잔량", bundle: .wattMac))
        .accessibilityValue(text)
    }
}
