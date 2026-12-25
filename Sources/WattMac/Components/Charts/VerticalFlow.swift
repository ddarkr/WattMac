import SwiftUI

struct VerticalFlow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let reading: Reading
    private let column = (PopoverView.width - 2 * PopoverView.inset) / 4
    private var showAdapter: Bool { reading.connected != false }
    private var motion: Animation? { reduceMotion ? nil : .easeInOut(duration: 0.36) }

    var body: some View {
        let flow = PowerFlow(reading)
        let scale = scale(for: flow)
        VStack(spacing: 0) {
            SupplyBands(
                flow: flow, column: column, showAdapter: showAdapter, batteryOffset: showAdapter ? column : 0,
                feed: flow.feed * scale, charge: flow.charge * scale, drain: flow.drain * scale
            )
            .animation(motion, value: reading.date)

            VStack(spacing: 0) {
                flow.mac.caption.foregroundStyle(Ink.muted)
                flow.mac.amount(size: 37, unit: 19)
            }
            .frame(height: 76)
            .flowDescription(flow.mac)

            Group {
                if let message = flow.outputMessage {
                    notice(message)
                } else {
                    outgoing(flow, scale: scale)
                }
            }
            .frame(height: 74)

            HStack(spacing: 0) {
                ForEach(flow.loads, id: \.symbol) { load in
                    component(load)
                }
            }
            .frame(height: 72)
        }
        .frame(width: column * 4)
    }

    private func scale(for flow: PowerFlow) -> CGFloat {
        guard flow.peak > 0 else { return 0 }
        let largest = flow.loads.reduce(CGFloat.zero) { max($0, CGFloat($1.value ?? 0)) }
        // Reserve margins at both ends, between outlets and under the charge return.
        var scale = min(max(3.2, 64 / flow.peak), (2 * column - 16) / flow.peak)
        if flow.charge > 0 { scale = min(scale, 52 / flow.charge) }
        if largest > 0, flow.outputMessage == nil { scale = min(scale, (column - 8) / largest) }
        return scale
    }

    private func component(_ metric: FlowMetric) -> some View {
        VStack(spacing: 4) {
            Image(systemName: metric.symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(metric.value == nil ? Ink.muted : metric.color)
                .frame(height: 20)
            Group {
                if let compactTitle = metric.compactTitle {
                    ViewThatFits(in: .horizontal) {
                        Text(metric.title)
                        Text(compactTitle)
                    }
                } else {
                    Text(metric.title)
                }
            }
            .font(.system(size: 13, weight: .medium))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .foregroundStyle(Ink.muted)
            .padding(.horizontal, 4)
            metric.amount(size: 16, unit: 11)
                .padding(.horizontal, 2)
        }
        .frame(width: column)
        .flowDescription(metric)
    }

    private func notice(_ message: String) -> some View {
        Text(message)
            .foregroundStyle(Ink.muted)
            .font(.callout)
            .multilineTextAlignment(.center)
    }

    private func outgoing(_ flow: PowerFlow, scale: CGFloat) -> some View {
        let macWidth = flow.demand * scale
        return ZStack(alignment: .top) {
            ForEach(flow.loads.indices, id: \.self) { index in
                let load = flow.loads[index]
                let preceding = flow.loads.prefix(index).reduce(0) { $0 + ($1.value ?? 0) }
                let width = CGFloat(load.value ?? 0) * scale
                LoadBand(
                    color: load.color, start: 2 * column - macWidth / 2 + preceding * scale,
                    end: (CGFloat(index) + 0.5) * column - width / 2, width: width
                )
            }
            Capsule().fill(Ink.use).frame(width: macWidth, height: 4)
        }
        .animation(motion, value: reading.date)
        .accessibilityHidden(true)
    }
}

@Animatable
private struct SupplyBands: View {
    let flow: PowerFlow
    let column: CGFloat
    let showAdapter: Bool
    var batteryOffset: CGFloat
    var feed: CGFloat
    var charge: CGFloat
    var drain: CGFloat

    private func source(_ metric: FlowMetric) -> some View {
        VStack(spacing: 4) {
            metric.caption.foregroundStyle(Ink.muted)
            metric.amount(size: 20, unit: 14, tinted: true)
        }
        .frame(width: 2 * column)
        .flowDescription(metric)
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                if showAdapter {
                    source(flow.adapter)
                        .offset(x: -column)
                        .transition(.opacity.combined(with: .offset(x: -column)))
                }
                source(flow.battery)
                    .offset(x: batteryOffset)
                    .transaction { $0.animation = nil }
            }
            .frame(width: column * 4, height: 46)
            .clipped()
            .padding(.bottom, 8)
            Group {
                if let message = flow.inputMessage {
                    Text(message).foregroundStyle(Ink.muted).font(.callout)
                        .multilineTextAlignment(.center)
                } else {
                    ribbons
                }
            }
            .frame(height: 92)
        }
    }

    private var ribbons: some View {
        Canvas { context, size in
            let adapter = column - (feed + charge) / 2
            let battery = 2 * column + batteryOffset - (charge + drain) / 2
            let mac = 2 * column - (feed + drain) / 2
            let bottom = size.height - 2
            context.ribbon(
                from: CGPoint(x: adapter, y: 2), to: CGPoint(x: mac, y: bottom),
                width: feed, colors: (Ink.input.opacity(0.38), Ink.use.opacity(0.42)), underCharge: charge > 0
            )
            context.flowCap(CGPoint(x: adapter, y: 2), width: feed + charge, color: Ink.input)
            if charge > 0 {
                context.chargeReturn(from: adapter + feed, to: battery, width: charge)
                context.flowCap(CGPoint(x: battery, y: 2), width: charge, color: Ink.charge)
            }
            // Both widths can be nonzero while transitioning between charging and discharging.
            context.ribbon(
                from: CGPoint(x: battery + charge, y: 2), to: CGPoint(x: mac + feed, y: bottom),
                width: drain, colors: (Ink.drain.opacity(0.38), Ink.use.opacity(0.42))
            )
            context.flowCap(CGPoint(x: battery + charge, y: 2), width: drain, color: Ink.drain)
            context.flowCap(CGPoint(x: mac, y: bottom), width: feed + drain, color: Ink.use)
        }
        .overlay(alignment: .top) {
            ZStack {
                if feed + charge > 0 {
                    Image(systemName: "arrow.down").offset(x: -column)
                }
                if charge + drain > 0 {
                    Image(systemName: charge > drain ? "arrow.up" : "arrow.down")
                        .offset(x: batteryOffset)
                }
            }
            .font(.system(size: 14, weight: .bold))
            .padding(.top, 10)
            .transaction { $0.animation = nil }
        }
        .accessibilityHidden(true)
    }
}

@Animatable
private struct LoadBand: View {
    let color: Color
    var start: CGFloat
    var end: CGFloat
    var width: CGFloat

    var body: some View {
        Canvas { context, size in
            let outlet = CGPoint(x: end, y: size.height - 2)
            context.ribbon(
                from: CGPoint(x: start, y: 2), to: outlet,
                width: width, colors: (Ink.use.opacity(0.38), color.opacity(0.42))
            )
            context.flowCap(outlet, width: width, color: color)
        }
    }
}
