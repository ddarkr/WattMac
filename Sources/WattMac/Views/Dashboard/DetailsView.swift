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
                Text("—  측정값 없음")
                Text("≈  추정값")
                Spacer()
                Text("확인 시각  \(reading.date.formatted(.dateTime.hour().minute().second()))")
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
            HStack {
                Image(systemName: symbol).foregroundStyle(color).frame(width: 22)
                Text(title).font(Typography.sectionTitle).accessibilityAddTraits(.isHeader)
                Spacer()
                Text(note).font(Typography.annotation).foregroundStyle(Ink.muted)
            }
            content()
        }
        .padding(20)
        .background(Ink.panel, in: RoundedRectangle(cornerRadius: 18))
    }

    private var battery: some View {
        panel("배터리", flow.battery.symbol, Ink.charge, reading.batteryStatus) {
            HStack(spacing: 6) {
                summary("잔량", MenuMetric.percent.text(reading), color: Ink.charge)
                summary("최대 용량", measurement(reading.health, unit: "%", decimals: 0))
                summary("온도", MenuMetric.temperature.text(reading))
                summary("사이클", reading.cycles.map { "\($0)회" } ?? "—")
            }
            VStack(spacing: 12) {
                capacityRow("남은 용량", reading.remainingMAh, Ink.charge)
                capacityRow("완전 충전 용량", reading.fullMAh, Ink.use)
                capacityRow("설계 용량", reading.designMAh, Ink.other)
            }
            Divider()
            VStack(spacing: 8) {
                metricRow("충전 완료까지", duration(reading.minutesToFull))
                metricRow("예상 사용 시간", duration(reading.minutesToEmpty))
            }
        }
    }

    private func summary(_ title: String, _ value: String, color: Color = .primary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.metricCaption) {
            Text(title).font(Typography.annotation).foregroundStyle(Ink.muted)
            Text(value).font(.system(size: 20, weight: .semibold)).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func capacityRow(_ title: String, _ value: Int?, _ color: Color) -> some View {
        HStack {
            Text(title).foregroundStyle(Ink.muted).frame(width: 92, alignment: .leading)
            Meter(value: value.map(Double.init), maximum: reading.designMAh.map(Double.init), color: color)
            Text(capacity(value)).fontWeight(.medium).frame(width: 98, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private var adapter: some View {
        panel("어댑터와 전력 공급", flow.adapter.symbol, Ink.input, flow.adapter.title) {
            HStack(alignment: .firstTextBaseline) {
                flow.adapter.amount(size: 30, unit: 15).flowDescription(flow.adapter)
                Spacer()
                Text("최대 출력 \(watts(reading.ratedWatts))")
                    .foregroundStyle(Ink.muted)
                    .help("Mac과 어댑터가 연결할 때 정한 최대 출력입니다.")
            }
            Meter(value: flow.adapter.value, maximum: reading.ratedWatts, color: Ink.input)
            HStack(spacing: 24) {
                metricRow("입력 전압", measurement(reading.inputVolts, unit: " V", decimals: 2))
                metricRow("입력 전류", measurement(reading.inputAmps, unit: " A", decimals: 2))
            }
            HStack(spacing: 24) {
                metricRow("배터리 전력", MenuMetric.battery.text(reading)).help("+ 충전, − 방전")
                metricRow("Mac 소비 전력", MenuMetric.system.text(reading)).flowDescription(flow.mac)
            }
        }
    }

    private var components: some View {
        let remainder = reading.chipRemainder
        let parts = [
            ("CPU", reading.cpu), ("GPU", reading.gpu), ("Neural Engine", reading.ane),
            ("메모리", reading.memory), ("DCS", reading.dcs)
        ]
        let peak = max(parts.compactMap(\.1).max() ?? 0, remainder ?? 0)
        return panel("부품별 추정 전력", "cpu", Ink.use, "전체 \(MenuMetric.system.text(reading))") {
            LoadBar(flow: flow)
            HStack(spacing: 4) {
                ForEach(flow.loads, id: \.symbol) { load in
                    VStack(alignment: .leading, spacing: Spacing.metricCaption) {
                        HStack(spacing: 6) {
                            Circle().fill(load.value == nil ? Ink.muted : load.color).frame(width: 8, height: 8)
                            Text(load.title)
                                .font(Typography.annotation)
                                .foregroundStyle(Ink.muted)
                        }
                        load.amount(size: 16, unit: 12)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .flowDescription(load)
                }
            }
            Divider()
            VStack(spacing: 9) {
                ForEach(parts, id: \.0) { name, value in
                    component(name, value, peak: peak)
                }
                if let remainder {
                    component("칩 내부 기타", remainder, peak: peak, estimated: true)
                        .help("칩 전체 전력에서 CPU, GPU, ANE, DRAM, DCS를 뺀 값입니다.")
                }
            }
            Text("기타·미분류는 전체 소비 전력에서 측정된 부품 전력을 뺀 값입니다.")
                .font(Typography.annotation).foregroundStyle(Ink.muted)
                .help(PowerFlow.residualNote)
        }
    }

    private func component(_ title: String, _ value: Double?, peak: Double, estimated: Bool = false) -> some View {
        HStack {
            Text(title).foregroundStyle(Ink.muted).frame(width: 100, alignment: .leading)
            Meter(value: value, maximum: peak, color: Ink.use)
            Text((estimated ? "≈" : "") + watts(value))
                .fontWeight(.medium)
                .frame(width: 80, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private var applications: some View {
        let cores = max(1, Int(ceil((reading.apps.first?.cpuPercent ?? 0) / 100)))
        return panel("앱별 CPU 사용률", "square.grid.2x2", Ink.input, "코어 1개 = 100%") {
            if reading.apps.isEmpty {
                Text("현재 표시할 앱 사용량이 없습니다.").foregroundStyle(Ink.muted)
            } else {
                ForEach(reading.apps.indices, id: \.self) { index in
                    let app = reading.apps[index]
                    HStack {
                        Text("\(index + 1)").foregroundStyle(Ink.muted).frame(width: 16)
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
