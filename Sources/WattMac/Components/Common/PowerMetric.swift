import SwiftUI

struct PowerMetric: View {
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 8) {
            Text(title).foregroundStyle(Ink.muted)
            Text(value).fontWeight(.semibold)
        }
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
