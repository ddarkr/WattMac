import SwiftUI

struct MenuBarSettings: View {
    @ObservedObject var model: MonitorController
    @ObservedObject var prefs: Preferences
    let settings: SettingsController
    @State private var dropTarget: MenuMetric?

    var body: some View {
        let available = settings.availableMetrics
        VStack(alignment: .leading, spacing: 22) {
            preview
            VStack(spacing: 9) {
                HStack {
                    Text(String(localized: "표시 중", bundle: .wattMac))
                        .font(.system(size: 12, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if prefs.menuItems.count > 1 {
                        Text(String(localized: "드래그해서 순서를 바꾸세요.", bundle: .wattMac))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.leading, 2)
                VStack(spacing: 0) {
                    ForEach(prefs.menuItems) { metric in
                        if metric != prefs.menuItems.first { Divider() }
                        displayedRow(metric)
                    }
                }
                .settingsGroup()
            }
            if !available.isEmpty {
                VStack(alignment: .leading, spacing: 9) {
                    Text(String(localized: "추가할 수 있는 항목", bundle: .wattMac))
                        .font(.system(size: 12, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                        .padding(.leading, 2)
                    VStack(spacing: 0) {
                        ForEach(available) { metric in
                            if metric != available.first { Divider() }
                            availableRow(metric)
                        }
                    }
                    .settingsGroup()
                }
            }
            interval
        }
    }

    private var preview: some View {
        let display = MenuDisplay(items: prefs.menuItems, styles: prefs.menuStyles, reading: model.reading)
        return HStack(spacing: 12) {
            Text(String(localized: "미리 보기", bundle: .wattMac))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Ink.muted)
                .fixedSize()
            Image(nsImage: display.image)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: 18, alignment: .trailing)
                .accessibilityLabel(display.labels.joined(separator: ", "))
        }
        .padding(.horizontal, 16)
        .frame(height: 50)
        .background(Ink.use.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
    }

    private func move(_ metric: MenuMetric, direction: MoveCommandDirection) {
        guard let index = prefs.menuItems.firstIndex(of: metric) else { return }
        switch direction {
        case .up where index > 0: settings.moveMetric(metric, to: index - 1)
        case .down where index + 1 < prefs.menuItems.count: settings.moveMetric(metric, to: index + 1)
        default: break
        }
    }

    private func displayedRow(_ metric: MenuMetric) -> some View {
        HStack(spacing: 12) {
            if prefs.menuItems.count > 1 {
                HStack(spacing: 10) {
                    Image(systemName: "line.3.horizontal")
                        .foregroundStyle(.tertiary)
                        .frame(width: 16)
                        .accessibilityHidden(true)
                    metricLabel(metric)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                .draggable(dragValue(metric))
                .focusable()
                .onMoveCommand { move(metric, direction: $0) }
                .contextMenu { moveActions(metric) }
                .accessibilityElement(children: .combine)
                .accessibilityActions { moveActions(metric) }
            } else {
                metricLabel(metric)
            }
            Picker(
                String(localized: "\(metric.title) 표시 방식", bundle: .wattMac),
                selection: Binding(
                    get: { prefs.menuStyles[metric] ?? .symbolAndValue },
                    set: { prefs.menuStyles[metric] = $0 }
                )
            ) {
                ForEach(metric.styles, id: \.self) { style in
                    Text(style.title).tag(style)
                }
            }
            .labelsHidden()
            .frame(minWidth: 142)
            .fixedSize()
            removeButton(metric)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .background(Ink.use.opacity(dropTarget == metric ? 0.1 : 0), in: RoundedRectangle(cornerRadius: 8))
        .dropDestination(for: String.self) { values, _ in
            guard values.count == 1, let source = prefs.menuItems.first(where: { dragValue($0) == values.first }),
                  source != metric, let destination = prefs.menuItems.firstIndex(of: metric) else { return false }
            settings.moveMetric(source, to: destination)
            return true
        } isTargeted: { targeted in
            if targeted || dropTarget == metric { dropTarget = targeted ? metric : nil }
        }
    }

    private func dragValue(_ metric: MenuMetric) -> String {
        "WattMac.menuMetric:\(metric.rawValue)"
    }

    @ViewBuilder
    private func moveActions(_ metric: MenuMetric) -> some View {
        if let index = prefs.menuItems.firstIndex(of: metric) {
            if index > 0 {
                Button(String(localized: "\(metric.title) 위로 이동", bundle: .wattMac)) {
                    settings.moveMetric(metric, to: index - 1)
                }
            }
            if index < prefs.menuItems.count - 1 {
                Button(String(localized: "\(metric.title) 아래로 이동", bundle: .wattMac)) {
                    settings.moveMetric(metric, to: index + 1)
                }
            }
        }
    }

    private func removeButton(_ metric: MenuMetric) -> some View {
        let lastItem = prefs.menuItems.count == 1
        let title = String(localized: "\(metric.title) 제거", bundle: .wattMac)
        return Button {
            settings.setMetric(metric, enabled: false)
        } label: {
            Image(systemName: "minus.circle")
                .font(.system(size: 16))
                .foregroundStyle(.secondary)
                .frame(width: 20, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .disabled(lastItem)
        .help(lastItem ? String(localized: "메뉴 막대에 최소 한 항목은 표시해야 합니다.", bundle: .wattMac) : title)
    }

    private func availableRow(_ metric: MenuMetric) -> some View {
        HStack(spacing: 12) {
            metricLabel(metric)
            Button(String(localized: "추가", bundle: .wattMac), systemImage: "plus") {
                settings.setMetric(metric, enabled: true)
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Ink.use)
            .accessibilityLabel(String(localized: "\(metric.title) 추가", bundle: .wattMac))
        }
        .frame(minHeight: 44)
    }

    private func metricLabel(_ metric: MenuMetric) -> some View {
        let color = switch metric {
        case .system: Ink.use
        case .input: Ink.input
        case .percent, .battery: Ink.charge
        case .temperature: Ink.drain
        }
        return HStack(spacing: 10) {
            Image(systemName: metric.symbol)
                .font(.system(size: 15))
                .foregroundStyle(color)
                .frame(width: 21)
                .accessibilityHidden(true)
            Text(metric.title)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var interval: some View {
        let title = String(localized: "갱신 주기", bundle: .wattMac)
        return HStack(spacing: 10) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 15))
                .foregroundStyle(Ink.muted)
                .frame(width: 21)
                .accessibilityHidden(true)
            Text(title)
            Spacer()
            Picker(title, selection: $prefs.interval) {
                ForEach(Preferences.intervals, id: \.self) { seconds in
                    Text(String(localized: "\(Int(seconds))초", bundle: .wattMac)).tag(seconds)
                }
            }
            .labelsHidden()
            .frame(minWidth: 84)
            .fixedSize()
        }
        .frame(minHeight: 44)
        .settingsGroup()
    }
}
