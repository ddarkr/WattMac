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
                    Text("WattMac").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                }
                Spacer()
                if !compact {
                    Text(model.reading.connectionStatus).foregroundStyle(Ink.muted)
                }
                BatteryIndicator(percent: model.reading.percent, compact: compact)
                if !compact {
                    Divider().overlay(Ink.rule).frame(height: 16)
                }
                Button("설정", systemImage: "gearshape", action: settings)
                    .labelStyle(.iconOnly)
                    .font(.title2)
                    .foregroundStyle(Ink.muted)
                    .buttonStyle(.borderless)
                    .keyboardShortcut(",")
                    .help("설정")
                    .accessibilityLabel("설정")
            }
            .frame(height: titlebarHeight)
            if let error = model.errorMessage {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(Ink.drain)
                    Text(error).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("오류 닫기", systemImage: "xmark.circle") { model.errorMessage = nil }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .help("오류 닫기")
                }
                .font(.callout)
                .padding(.bottom, compact ? 0 : 10)
            }
        }
    }
}
