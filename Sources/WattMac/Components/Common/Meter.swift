import SwiftUI

struct Meter: View {
    let value: Double?
    let maximum: Double?
    let color: Color
    var divisions = 1

    var body: some View {
        Canvas { context, size in
            guard let maximum, maximum > 0, let value else { return }
            let fill = min(1, max(0, value / maximum)) * size.width
            let track = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: size.height / 2)
            context.fill(track, with: .color(Ink.muted.opacity(0.2)))
            context.fill(
                Path(roundedRect: CGRect(x: 0, y: 0, width: fill, height: size.height), cornerRadius: size.height / 2),
                with: .color(color)
            )
            for index in 1 ..< divisions {
                let position = size.width * CGFloat(index) / CGFloat(divisions)
                context.fill(
                    Path(CGRect(x: position - 1, y: 0, width: 2, height: size.height)),
                    with: .color(Ink.panel)
                )
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}
