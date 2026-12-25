import SwiftUI

struct DetailsView: View {
    let reading: Reading
    let flow: PowerFlow

    var body: some View {
        VStack(spacing: 14) {
            HStack(alignment: .top, spacing: Spacing.panelGap) {
                VStack(spacing: Spacing.panelGap) {
                    battery
                    adapter
                }
                .frame(maxWidth: .infinity)
                VStack(spacing: Spacing.panelGap) {
                    components
                    applications
                }
                .frame(maxWidth: .infinity)
            }
            HStack(spacing: 24) {
                Text(String(localized: "—  측정값 없음", bundle: .wattMac))
                Text(String(localized: "≈  추정값", bundle: .wattMac))
                Spacer()
                let time = reading.date.formatted(.dateTime.hour().minute().second())
                Text(String(localized: "확인 시각  \(time)", bundle: .wattMac))
            }
            .font(Typography.annotation)
            .foregroundStyle(Ink.muted)
        }
        .textSelection(.enabled)
    }

    private func panel(
        _ title: String, _ symbol: String, _ color: Color, _ note: String, @ViewBuilder content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            let heading = HStack {
                Image(systemName: symbol).foregroundStyle(color).frame(width: 22)
                Text(title).font(Typography.sectionTitle).accessibilityAddTraits(.isHeader)
            }
            let detail = Text(note).font(Typography.annotation).foregroundStyle(Ink.muted)
            ViewThatFits(in: .horizontal) {
                HStack {
                    heading
                    Spacer(minLength: 12)
                    detail
                }
                VStack(alignment: .leading, spacing: Spacing.metricCaption) {
                    heading
                    detail
                }
            }
            content()
        }
        .padding(20)
        .background(Ink.panel, in: RoundedRectangle(cornerRadius: 18))
    }

    private var battery: some View {
        panel(String(localized: "배터리", bundle: .wattMac), flow.battery.symbol, Ink.charge, reading.batteryStatus) {
            HStack(alignment: .lastTextBaseline, spacing: 0) {
                summary(
                    String(localized: "잔량", bundle: .wattMac),
                    MenuMetric.percent.text(reading), color: Ink.charge
                )
                Spacer(minLength: 8)
                summary(
                    String(localized: "최대 용량", bundle: .wattMac),
                    measurement(reading.health, unit: "%", decimals: 0)
                )
                Spacer(minLength: 8)
                summary(String(localized: "온도", bundle: .wattMac), MenuMetric.temperature.text(reading))
                Spacer(minLength: 8)
                summary(
                    String(localized: "사이클", bundle: .wattMac),
                    reading.cycles.map { String(localized: "\($0.formatted())회", bundle: .wattMac) } ?? "—"
                )
            }
            VStack(spacing: 12) {
                capacityRow(String(localized: "남은 용량", bundle: .wattMac), reading.remainingMAh, Ink.charge)
                capacityRow(String(localized: "완전 충전 용량", bundle: .wattMac), reading.fullMAh, Ink.use)
                capacityRow(String(localized: "설계 용량", bundle: .wattMac), reading.designMAh, Ink.other)
            }
            Divider()
            VStack(spacing: 8) {
                metricRow(String(localized: "충전 완료까지", bundle: .wattMac), duration(reading.minutesToFull))
                metricRow(String(localized: "예상 사용 시간", bundle: .wattMac), duration(reading.minutesToEmpty))
            }
        }
    }

    private func summary(_ title: String, _ value: String, color: Color = .primary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.metricCaption) {
            Text(title).font(Typography.annotation).foregroundStyle(Ink.muted)
            Text(value).font(.system(size: 20, weight: .semibold)).foregroundStyle(color)
                .fixedSize(horizontal: true, vertical: false)
        }
        .accessibilityElement(children: .combine)
    }

    private func capacityRow(_ title: String, _ value: Int?, _ color: Color) -> some View {
        HStack {
            Text(title).foregroundStyle(Ink.muted).frame(width: 132, alignment: .leading)
            Meter(value: value.map(Double.init), maximum: reading.designMAh.map(Double.init), color: color)
            Text(capacity(value)).fontWeight(.medium).frame(width: 98, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private var adapter: some View {
        panel(
            String(localized: "어댑터와 전력 공급", bundle: .wattMac),
            flow.adapter.symbol, Ink.input, flow.adapter.title
        ) {
            HStack(alignment: .firstTextBaseline) {
                flow.adapter.amount(size: 30, unit: 15).flowDescription(flow.adapter)
                Spacer()
                Text(String(localized: "최대 출력 \(watts(reading.ratedWatts))", bundle: .wattMac))
                    .foregroundStyle(Ink.muted)
                    .help(String(localized: "Mac과 어댑터가 연결할 때 정한 최대 출력입니다.", bundle: .wattMac))
            }
            Meter(value: flow.adapter.value, maximum: reading.ratedWatts, color: Ink.input)
            let voltage = metricRow(
                String(localized: "입력 전압", bundle: .wattMac),
                measurement(reading.inputVolts, unit: " V", decimals: 2)
            )
            let current = metricRow(
                String(localized: "입력 전류", bundle: .wattMac),
                measurement(reading.inputAmps, unit: " A", decimals: 2)
            )
            let batteryPower = metricRow(
                String(localized: "배터리 전력", bundle: .wattMac), MenuMetric.battery.text(reading)
            )
            .help(String(localized: "+ 충전, − 방전", bundle: .wattMac))
            let macPower = metricRow(flow.mac.title, MenuMetric.system.text(reading))
                .flowDescription(flow.mac)
            ViewThatFits(in: .horizontal) {
                Grid(horizontalSpacing: 24, verticalSpacing: 14) {
                    GridRow(alignment: .firstTextBaseline) {
                        voltage
                        current
                    }
                    GridRow(alignment: .firstTextBaseline) {
                        batteryPower
                        macPower
                    }
                }
                VStack(spacing: 8) {
                    voltage
                    current
                    batteryPower
                    macPower
                }
            }
        }
    }

    private var components: some View {
        let remainder = reading.chipRemainder
        let parts = [
            ("CPU", reading.cpu), ("GPU", reading.gpu), ("Neural Engine", reading.ane),
            (String(localized: "메모리", bundle: .wattMac), reading.memory), ("DCS", reading.dcs)
        ]
        let peak = max(parts.compactMap(\.1).max() ?? 0, remainder ?? 0)
        return panel(
            String(localized: "부품별 추정 전력", bundle: .wattMac), "cpu", Ink.use,
            String(localized: "전체 \(MenuMetric.system.text(reading))", bundle: .wattMac)
        ) {
            LoadBar(flow: flow)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    loadMetrics(flow.loads[...])
                }
                Grid(horizontalSpacing: 16, verticalSpacing: 10) {
                    GridRow(alignment: .lastTextBaseline) { loadMetrics(flow.loads.prefix(2)) }
                    GridRow(alignment: .lastTextBaseline) { loadMetrics(flow.loads.dropFirst(2)) }
                }
            }
            Divider()
            VStack(spacing: 9) {
                ForEach(parts.indices, id: \.self) { index in
                    component(parts[index].0, parts[index].1, peak: peak)
                }
                if let remainder {
                    component(
                        String(localized: "칩 내부 기타", bundle: .wattMac),
                        remainder, peak: peak, estimated: true
                    )
                    .help(String(
                        localized: "칩 전체 전력에서 CPU, GPU, ANE, DRAM, DCS를 뺀 값입니다.",
                        bundle: .wattMac
                    ))
                }
            }
            Text(String(
                localized: "기타·미분류는 전체 소비 전력에서 측정된 부품 전력을 뺀 값입니다.",
                bundle: .wattMac
            ))
            .font(Typography.annotation).foregroundStyle(Ink.muted)
            .help(PowerFlow.residualNote)
        }
    }

    private func loadMetrics(_ loads: ArraySlice<FlowMetric>) -> some View {
        ForEach(loads, id: \.symbol) { load in
            VStack(alignment: .leading, spacing: Spacing.metricCaption) {
                HStack(spacing: 6) {
                    Circle().fill(load.value == nil ? Ink.muted : load.color).frame(width: 8, height: 8)
                    Text(load.title).font(Typography.annotation).foregroundStyle(Ink.muted)
                }
                load.amount(size: 16, unit: 12)
            }
            .fixedSize()
            .frame(maxWidth: .infinity, alignment: .leading)
            .flowDescription(load)
        }
    }

    private func component(_ title: String, _ value: Double?, peak: Double, estimated: Bool = false) -> some View {
        HStack {
            Text(title).foregroundStyle(Ink.muted)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 132, alignment: .leading)
            Meter(value: value, maximum: peak, color: Ink.use)
            Text((estimated ? "≈" : "") + watts(value))
                .fontWeight(.medium)
                .frame(width: 80, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private var applications: some View {
        let cores = max(1, Int(ceil((reading.apps.first?.cpuPercent ?? 0) / 100)))
        return panel(
            String(localized: "앱별 CPU 사용률", bundle: .wattMac), "square.grid.2x2", Ink.input,
            String(localized: "코어 1개 = 100%", bundle: .wattMac)
        ) {
            if reading.apps.isEmpty {
                Text(String(localized: "현재 표시할 앱 사용량이 없습니다.", bundle: .wattMac))
                    .foregroundStyle(Ink.muted)
            } else {
                ForEach(reading.apps.indices, id: \.self) { index in
                    let app = reading.apps[index]
                    HStack {
                        Text((index + 1).formatted()).foregroundStyle(Ink.muted).frame(width: 16)
                        Text(app.name).lineLimit(1).frame(width: 110, alignment: .leading)
                        Meter(
                            value: app.cpuPercent, maximum: Double(cores) * 100,
                            color: Ink.input, divisions: cores
                        )
                        Text(measurement(app.cpuPercent, unit: "%", decimals: 1))
                            .fontWeight(.medium).frame(width: 74, alignment: .trailing)
                    }
                    .accessibilityElement(children: .combine)
                    .help(app.name)
                }
            }
        }
    }
}
