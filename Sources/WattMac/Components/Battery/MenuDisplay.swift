import AppKit

enum MenuStyle: String, CaseIterable {
    case symbolAndValue, value, icon, inside

    var title: String {
        switch self {
        case .symbolAndValue: String(localized: "아이콘과 수치", bundle: .wattMac)
        case .value: String(localized: "수치만", bundle: .wattMac)
        case .icon: String(localized: "아이콘만", bundle: .wattMac)
        case .inside: String(localized: "배터리 안에 표시", bundle: .wattMac)
        }
    }
}

extension MenuMetric {
    var styles: [MenuStyle] {
        switch self {
        case .percent: MenuStyle.allCases
        case .temperature: [.symbolAndValue, .value]
        default: [.symbolAndValue, .value, .inside]
        }
    }
}

struct MenuDisplay {
    let image: NSImage
    let labels: [String]

    init(items: [MenuMetric], styles: [MenuMetric: MenuStyle], reading: Reading) {
        var components: [NSImage] = []
        var titles: [String] = []
        for metric in items {
            let value = metric.text(reading)
            let charging = metric == .percent && (reading.battery ?? 0) > 0
            let title = metric.title
            let label = charging
                ? String(localized: "\(title) \(value), 충전 중", bundle: .wattMac)
                : String(localized: "\(title) \(value)", bundle: .wattMac, comment: "Menu bar metric and reading")
            titles.append(label)
            components.append(Self.component(
                metric, style: styles[metric] ?? .symbolAndValue,
                value: value, percent: reading.percent, charging: charging
            ))
        }
        labels = titles
        let width = components.reduce(CGFloat.zero) { $0 + $1.size.width } + CGFloat(max(0, components.count - 1)) * 8
        image = NSImage(size: NSSize(width: width, height: 18), flipped: false) { [components] _ in
            var point = NSPoint.zero
            for component in components {
                component.draw(at: point, from: .zero, operation: .sourceOver, fraction: 1)
                point.x += component.size.width + 8
            }
            return true
        }
        image.isTemplate = true
    }

    private static func component(
        _ metric: MenuMetric, style: MenuStyle, value: String, percent: Double?, charging: Bool
    ) -> NSImage {
        let inside = style == .inside
        let icon = style == .icon || style == .symbolAndValue
        let iconWidth: CGFloat = !icon ? 0 : (metric == .percent ? 26 : 17)
        let font = NSFont.monospacedDigitSystemFont(ofSize: inside ? 10.5 : 13, weight: inside ? .bold : .regular)
        let label = inside ? value.filter { $0 != "%" && $0 != " " } : value
        let text = NSAttributedString(
            string: style == .icon ? "" : label,
            attributes: [.font: font, .foregroundColor: NSColor.black, .kern: inside ? -0.5 : 0]
        )
        let size = inside ? .zero : text.size()
        let textX = style == .symbolAndValue ? iconWidth + 4 : 0
        let width = inside ? 30 : max(iconWidth, textX + ceil(size.width))
        return NSImage(size: NSSize(width: width, height: 18), flipped: false) { bounds in
            NSColor.black.set()
            if inside {
                battery(width: width, solid: true)
            } else if icon && metric == .percent {
                battery(width: iconWidth, percent: percent, charging: charging)
            } else if icon {
                let symbol = NSImage(systemSymbolName: metric.symbol, accessibilityDescription: nil)
                if let symbol {
                    let scale = min(iconWidth / symbol.size.width, 15 / symbol.size.height)
                    let rect = NSRect(
                        x: 0, y: 0, width: symbol.size.width * scale, height: symbol.size.height * scale
                    )
                    symbol.draw(in: rect.offsetBy(dx: (iconWidth - rect.width) / 2, dy: bounds.midY - rect.midY))
                }
            }
            if inside, let context = NSGraphicsContext.current?.cgContext {
                drawInside(text, bodyWidth: width - 3, percent: metric == .percent, charging: charging, in: context)
            } else if style != .icon {
                text.draw(at: NSPoint(x: textX, y: (18 - size.height) / 2))
            }
            return true
        }
    }

    private static func drawInside(
        _ text: NSAttributedString, bodyWidth: CGFloat, percent: Bool, charging: Bool, in context: CGContext
    ) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        context.setBlendMode(.destinationOut)
        if percent {
            let line = CTLineCreateWithAttributedString(text)
            let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            let inset: CGFloat = charging ? 9 : 0
            let scale = min(1, (bodyWidth - 4 - inset) / ink.width)
            let center = (bodyWidth + inset) / 2
            if charging {
                let left = center - ink.width * scale / 2 - inset
                bolt(center: left + 4, height: 11).fill()
            }
            context.translateBy(x: center, y: 9)
            context.scaleBy(x: scale, y: 1)
            context.textMatrix = .identity
            context.textPosition = CGPoint(x: -ink.midX, y: -ink.midY)
            CTLineDraw(line, context)
            return
        }

        let size = text.size()
        context.translateBy(x: bodyWidth / 2, y: 0)
        context.scaleBy(x: min(1, (bodyWidth - 4) / size.width), y: 1)
        text.draw(at: NSPoint(x: -size.width / 2, y: (18 - size.height) / 2))
    }

    private static func bolt(center: CGFloat, height: CGFloat) -> NSBezierPath {
        func point(_ horizontal: CGFloat, _ vertical: CGFloat) -> NSPoint {
            NSPoint(x: center + horizontal * height, y: 9 + vertical * height)
        }
        let path = NSBezierPath()
        path.move(to: point(0.16, 0.5))
        path.line(to: point(-0.36, -0.1))
        path.line(to: point(-0.08, -0.1))
        path.line(to: point(-0.16, -0.5))
        path.line(to: point(0.36, 0.1))
        path.line(to: point(0.08, 0.1))
        path.close()
        path.lineJoinStyle = .round
        return path
    }

    private static func battery(width: CGFloat, solid: Bool = false, percent: Double? = nil, charging: Bool = false) {
        let body = NSRect(x: 0, y: solid ? 1.5 : 2.5, width: width - 3, height: solid ? 15 : 13)
        let shell = NSBezierPath(roundedRect: body, xRadius: 4.5, yRadius: 4.5)
        let terminal = NSBezierPath()
        terminal.appendArc(withCenter: NSPoint(x: width - 2, y: 9), radius: 2, startAngle: -90, endAngle: 90)
        NSColor.black.withAlphaComponent(0.6).setFill()
        terminal.fill()
        NSColor.black.withAlphaComponent(solid ? 1 : 0.32).setFill()
        shell.fill()
        guard !solid else { return }

        NSColor.black.setFill()
        if let percent {
            NSGraphicsContext.saveGraphicsState()
            shell.addClip()
            var fill = body
            fill.size.width *= min(100, max(0, percent)) / 100
            fill.fill()
            NSGraphicsContext.restoreGraphicsState()
        } else if !charging {
            NSBezierPath(roundedRect: NSRect(x: body.midX - 3, y: 8, width: 6, height: 2),
                         xRadius: 1, yRadius: 1).fill()
        }
        if charging {
            let bolt = bolt(center: body.midX, height: 15)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current?.cgContext.setBlendMode(.clear)
            bolt.lineWidth = 3.5
            bolt.stroke()
            NSGraphicsContext.restoreGraphicsState()
            bolt.lineWidth = 0.8
            bolt.stroke()
            bolt.fill()
        }
    }
}
