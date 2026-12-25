import SwiftUI

// Flow coordinates: x spans the stream, y follows it. The dashboard transposes the canvas.
extension GraphicsContext {
    func flowCap(_ point: CGPoint, width: CGFloat, color: Color) {
        guard width > 0 else { return }
        let area = CGRect(x: point.x, y: point.y - 2, width: width, height: 4)
        fill(Path(roundedRect: area, cornerRadius: 2), with: .color(color))
    }

    func ribbon(
        from start: CGPoint, to end: CGPoint, width: CGFloat, colors: (Color, Color),
        underCharge: Bool = false
    ) {
        guard width > 0 else { return }
        let right = end.x + width
        let span = end.y - start.y
        let first = start.y + span * (underCharge ? 0.96 : 0.52)
        let last = end.y - span * (underCharge ? 0.24 : 0.52)
        var path = Path()
        path.move(to: start)
        path.addCurve(
            to: end, control1: CGPoint(x: start.x, y: first),
            control2: CGPoint(x: end.x, y: last)
        )
        path.addLine(to: CGPoint(x: right, y: end.y))
        path.addCurve(
            to: CGPoint(x: start.x + width, y: start.y),
            control1: CGPoint(x: right, y: last), control2: CGPoint(x: start.x + width, y: first)
        )
        path.closeSubpath()
        let gradient = Gradient(colors: [colors.0, colors.1])
        fill(
            path,
            with: .linearGradient(
                gradient, startPoint: CGPoint(x: 0, y: start.y), endPoint: CGPoint(x: 0, y: end.y)
            )
        )
    }

    func chargeReturn(from start: CGFloat, to end: CGFloat, width: CGFloat) {
        let center = (start + width + end) / 2
        let depth = min(21, 60 - width)
        var path = Path()
        path.move(to: CGPoint(x: start, y: 2))
        // Nested half ellipses keep the same thickness through the turn.
        func arc(_ left: CGFloat, _ right: CGFloat, radius: CGFloat) {
            let tangent: CGFloat = 0.552285
            path.addCurve(
                to: CGPoint(x: center, y: 2 + radius),
                control1: CGPoint(x: left, y: 2 + tangent * radius),
                control2: CGPoint(x: center + tangent * (left - center), y: 2 + radius)
            )
            path.addCurve(
                to: CGPoint(x: right, y: 2),
                control1: CGPoint(x: center + tangent * (right - center), y: 2 + radius),
                control2: CGPoint(x: right, y: 2 + tangent * radius)
            )
        }
        arc(start, end + width, radius: depth + width)
        path.addLine(to: CGPoint(x: end, y: 2))
        arc(end, start + width, radius: depth)
        path.closeSubpath()
        let gradient = Gradient(colors: [Ink.input.opacity(0.38), Ink.charge.opacity(0.46)])
        fill(
            path,
            with: .linearGradient(gradient, startPoint: CGPoint(x: start, y: 0), endPoint: CGPoint(x: end, y: 0))
        )
    }
}
