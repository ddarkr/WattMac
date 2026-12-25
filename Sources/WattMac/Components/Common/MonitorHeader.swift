import SwiftUI

struct MonitorHeader: View {
    @ObservedObject var model: MonitorController
    var titlebarHeight: CGFloat?
    let settings: () -> Void
    private var compact: Bool { titlebarHeight == nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 16) {
                HStack(spacing: 5) {
                    Image(nsImage: model.applicationIcon)
                        .resizable().frame(width: 24, height: 24).accessibilityHidden(true)
                    Text(verbatim: "WattMac").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                }
                Spacer()
                if !compact {
                    Text(model.reading.connectionStatus).foregroundStyle(Ink.muted)
                }
                BatteryIndicator(percent: model.reading.percent, compact: compact)
                if !compact {
                    Divider().overlay(Ink.rule).frame(height: 16)
                }
                let settingsTitle = String(localized: "설정", bundle: .wattMac)
                Button(settingsTitle, systemImage: "gearshape", action: settings)
                    .labelStyle(.iconOnly)
                    .font(.title2)
                    .foregroundStyle(Ink.muted)
                    .buttonStyle(.borderless)
                    .keyboardShortcut(",")
                    .help(settingsTitle)
                    .accessibilityLabel(settingsTitle)
            }
            .frame(height: titlebarHeight)
            if let error = model.errorMessage {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(Ink.drain)
                    Text(error).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    let dismissTitle = String(localized: "오류 닫기", bundle: .wattMac)
                    Button(dismissTitle, systemImage: "xmark.circle") { model.errorMessage = nil }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .help(dismissTitle)
                }
                .font(.callout)
                .padding(.bottom, compact ? 0 : 10)
            }
        }
    }
}
