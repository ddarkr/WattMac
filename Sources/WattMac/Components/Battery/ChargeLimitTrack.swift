import SwiftUI

struct ChargeLimitTrack: View {
    @Binding var position: Double
    let steps: Int
    let onEditingChanged: (Bool) -> Void
    @FocusState private var focused: Bool

    static var rail: some View {
        Capsule().fill(.primary.opacity(0.13)).frame(height: 16)
    }

    nonisolated static func step(at x: CGFloat, spacing: CGFloat, steps: Int) -> Double {
        min(Double(steps), max(0, ((x - 8) / spacing).rounded()))
    }

    var body: some View {
        // Keep the native slider for keyboard and VoiceOver; track the full visible thumb with the mouse.
        Slider(value: $position, in: 0 ... Double(steps), step: 1, onEditingChanged: onEditingChanged)
            .focused($focused)
            .mask { Color.clear }
            .frame(height: 26)
            .overlay {
                GeometryReader { proxy in
                    let spacing = max(1, proxy.size.width - 16) / CGFloat(steps)
                    let thumb = 8 + spacing * position
                    let fill = position == Double(steps) ? proxy.size.width : thumb
                    ZStack(alignment: .leading) {
                        Self.rail
                        if position > 0 {
                            Capsule().fill(Ink.charge.opacity(0.77)).frame(width: fill, height: 16)
                        }
                        ForEach(0 ... steps, id: \.self) { index in
                            Circle().fill(.primary.opacity(0.5)).frame(width: 3, height: 3)
                                .offset(x: 6.5 + spacing * CGFloat(index))
                        }
                        Capsule().fill(.white).frame(width: 6, height: 26)
                            .shadow(color: .black.opacity(0.32), radius: 1)
                            .offset(x: thumb - 3)
                    }
                    .overlay {
                        if focused { Capsule().stroke(Color.accentColor, lineWidth: 2) }
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                focused = true
                                onEditingChanged(true)
                                position = Self.step(at: value.location.x, spacing: spacing, steps: steps)
                            }
                            .onEnded { value in
                                position = Self.step(at: value.location.x, spacing: spacing, steps: steps)
                                onEditingChanged(false)
                            }
                    )
                }
                .accessibilityHidden(true)
            }
    }
}
