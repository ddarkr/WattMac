import SwiftUI

struct HorizontalFlow: View {
    let flow: PowerFlow
    let status: String

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text(String(localized: "전력 공급", bundle: .wattMac))
                Spacer()
                Text(String(localized: "소비 전력 구성", bundle: .wattMac))
                    .frame(width: 198, alignment: .leading)
            }
            .font(.headline)
            .foregroundStyle(Ink.muted)
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 0) {
                    source(flow.adapter)
                    source(flow.battery)
                }
                .frame(width: 168, alignment: .leading)
                streams(message: flow.inputMessage, incoming: true)
                VStack(spacing: 12) {
                    Image(systemName: flow.mac.symbol)
                        .font(.system(size: 25))
                        .foregroundStyle(Ink.use)
                    Text(flow.mac.title).font(.title3.bold())
                    flow.mac.amount(size: 48, unit: 24).flowDescription(flow.mac)
                    Text(status).font(.callout).foregroundStyle(Ink.muted).multilineTextAlignment(.center)
                }
                .frame(width: 182)
                streams(message: flow.outputMessage, incoming: false)
                VStack(spacing: 0) {
                    ForEach(flow.loads, id: \.symbol) { load in
                        HStack(spacing: 10) {
                            Image(systemName: load.symbol)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(load.value == nil ? Ink.muted : load.color)
                                .frame(width: 20)
                            Text(load.title).fontWeight(.medium)
                            Spacer(minLength: 0)
                            load.amount(size: 17, unit: 12)
                        }
                        .frame(width: 198, height: 56)
                        .flowDescription(load)
                    }
                }
            }
            .frame(height: 224)
        }
    }

    private func source(_ metric: FlowMetric) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            metric.caption
            metric.amount(size: 30, unit: 16)
        }
        .frame(height: 112)
        .flowDescription(metric)
    }

    private var scale: CGFloat {
        guard flow.peak > 0 else { return 0 }
        var scale = 80 / flow.peak
        if flow.charge > 0 { scale = min(scale, 52 / flow.charge) }
        if flow.outputMessage == nil, let largest = flow.loads.lazy.compactMap(\.value).max(), largest > 0 {
            scale = min(scale, 50 / largest)
        }
        return scale
    }

    @ViewBuilder private func streams(message: String?, incoming: Bool) -> some View {
        if let message {
            Text(message)
                .font(.callout)
                .foregroundStyle(Ink.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        } else {
            Canvas { context, size in
                context.concatenate(CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0))
                if incoming {
                    drawSupply(in: context, length: size.width)
                } else {
                    drawLoads(in: context, length: size.width)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func drawSupply(in context: GraphicsContext, length: CGFloat) {
        let scale = scale
        let feed = flow.feed * scale
        let charge = flow.charge * scale
        let drain = flow.drain * scale
        let adapter = 56 - (feed + charge) / 2
        let battery = 168 - (charge + drain) / 2
        let center = 112 - (feed + drain) / 2
        let gap: CGFloat = drain > 0 && feed > 0 ? 3 : 0
        context.ribbon(
            from: CGPoint(x: adapter, y: 2), to: CGPoint(x: center - gap, y: length), width: feed,
            colors: (Ink.input.opacity(0.68), Ink.use.opacity(0.16)), underCharge: charge > 0
        )
        if charge > 0 {
            context.chargeReturn(from: adapter + feed, to: battery, width: charge)
        } else {
            context.ribbon(
                from: CGPoint(x: battery, y: 2), to: CGPoint(x: center + feed + gap, y: length), width: drain,
                colors: (Ink.drain.opacity(0.68), Ink.use.opacity(0.16))
            )
        }
        context.flowCap(CGPoint(x: adapter, y: 2), width: feed + charge, color: Ink.input)
        context.flowCap(CGPoint(x: battery, y: 2), width: charge + drain, color: flow.battery.color)
    }

    private func drawLoads(in context: GraphicsContext, length: CGFloat) {
        let scale = scale
        let count = flow.loads.count { ($0.value ?? 0) > 0 }
        var offset = 112 - (flow.demand * scale + CGFloat(count - 1) * 6) / 2
        for (index, load) in flow.loads.enumerated() {
            guard let value = load.value, value > 0 else { continue }
            let width = value * scale
            let end = CGPoint(x: CGFloat(index * 56 + 28) - width / 2, y: length - 2)
            context.ribbon(
                from: CGPoint(x: offset, y: 0), to: end, width: width,
                colors: (Ink.use.opacity(0.16), load.color.opacity(0.68))
            )
            context.flowCap(end, width: width, color: load.color)
            offset += width + 6
        }
    }
}
