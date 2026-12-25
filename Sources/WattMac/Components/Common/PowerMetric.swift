import SwiftUI

struct PowerMetric: View {
    let title: String
    let value: String
    var stacked = false

    var body: some View {
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.metricCaption))
            : AnyLayout(HStackLayout(spacing: 8))
        layout {
            Text(title).foregroundStyle(Ink.muted)
            Text(value).fontWeight(.semibold)
        }
        .fixedSize(horizontal: stacked, vertical: false)
        .accessibilityElement(children: .combine)
    }
}

func metricRow(_ title: String, _ value: String) -> some View {
    HStack(spacing: 6) {
        Text(title).foregroundStyle(Ink.muted)
        Spacer(minLength: 0)
        Text(value).fontWeight(.medium)
    }
    .lineLimit(1)
    .minimumScaleFactor(0.8)
    .accessibilityElement(children: .combine)
}
