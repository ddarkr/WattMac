import SwiftUI

struct LoadBar: View {
    let flow: PowerFlow

    var body: some View {
        if let message = flow.outputMessage {
            Text(message)
                .font(Typography.annotation)
                .foregroundStyle(Ink.muted)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Canvas { context, size in
                let total = flow.loads.reduce(0) { $0 + ($1.value ?? 0) }
                let count = flow.loads.count { ($0.value ?? 0) > 0 }
                let width = size.width - CGFloat(count - 1) * 3
                var offset: CGFloat = 0
                for load in flow.loads {
                    guard let value = load.value, value > 0 else { continue }
                    let rect = CGRect(x: offset, y: 0, width: width * value / total, height: size.height)
                    context.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(load.color))
                    offset = rect.maxX + 3
                }
            }
            .frame(height: 13)
            .accessibilityHidden(true)
        }
    }
}
