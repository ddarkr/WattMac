import SwiftUI

struct UpdateSettings: View {
    @ObservedObject private var updates = UpdateController.shared

    var body: some View {
        Text(String(localized: "업데이트", bundle: .wattMac))
            .font(.body.weight(.semibold))
            .accessibilityAddTraits(.isHeader)
            .padding(.top, 19)
            .padding(.leading, 2)
            .padding(.bottom, 8)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(String(localized: "현재 버전: \(updates.currentVersion)", bundle: .wattMac))
                Spacer()
                Button(updates.status.checkTitle, action: updates.check)
                    .disabled(updates.status.isBusy)
            }
            .frame(minHeight: 42)
            UpdateFeedback(status: updates.status)
            if let release = updates.release {
                Divider()
                release.updateHeading
                    .accessibilityAddTraits(.isHeader)
                    .padding(.vertical, 10)
                ReleaseDetails(release: release, updates: updates)
            } else if !updates.canInstall {
                ManualDownload()
                    .padding(.bottom, 12)
            }
            Divider()
            Toggle(isOn: $updates.automaticallyChecks) {
                Text(String(localized: "매일 업데이트 확인", bundle: .wattMac))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 42)
            if updates.canInstall {
                Divider()
                Toggle(isOn: $updates.automaticallyInstalls) {
                    Text(String(localized: "업데이트 자동 설치 후 WattMac 다시 시작", bundle: .wattMac))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .disabled(!updates.automaticallyChecks)
                .frame(minHeight: 42)
            }
        }
        .toggleStyle(.switch)
        .settingsGroup()
    }
}

struct UpdateNotice: View {
    @ObservedObject private var updates = UpdateController.shared

    var body: some View {
        if updates.status == .downloading || updates.status == .installing {
            UpdateFeedback(status: updates.status)
        } else if let release = updates.release {
            UpdateFeedback(status: updates.status)
            DisclosureGroup {
                ReleaseDetails(release: release, updates: updates)
                    .padding(.top, 8)
            } label: {
                release.updateHeading
            }
            .padding(.bottom, 10)
        } else if updates.status == .rolledBack || updates.status == .installFailed {
            HStack {
                UpdateFeedback(status: updates.status)
                Button(updates.status.checkTitle, action: updates.check)
                    .padding(.bottom, 10)
            }
        }
    }
}

private struct ReleaseDetails: View {
    let release: UpdateRelease
    @ObservedObject var updates: UpdateController

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if updates.canInstall {
                Button(String(localized: "설치 후 WattMac 다시 시작", bundle: .wattMac), action: updates.install)
                    .buttonStyle(.borderedProminent)
                    .tint(Ink.use)
                    .disabled(updates.status.isBusy)
            } else {
                ManualDownload()
            }
            if !release.notes.isEmpty {
                ReleaseNotesView(markdown: release.notes)
                    .equatable()
                    .id(release.version)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 12)
    }
}

private struct ReleaseNotesView: View, Equatable {
    let markdown: String
    @State private var expanded = false

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.markdown == rhs.markdown
    }

    var body: some View {
        let notes = ReleaseNotes(markdown)
        let previewCount = notes.preview.count
        let count = expanded ? notes.blocks.count : previewCount
        if count > 0 {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(0 ..< count, id: \.self) { index in
                    let block = notes.blocks[index]
                    if block.kind == .heading {
                        Text(block.text)
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.top, index == 0 ? 0 : 6)
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            marker(for: block.kind)
                                .foregroundStyle(Ink.use)
                            Text(block.text)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .font(.body)
                .lineSpacing(2)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                if previewCount < notes.blocks.count {
                    Button {
                        expanded.toggle()
                    } label: {
                        Label(
                            expanded ? String(localized: "접기", bundle: .wattMac)
                                : String(localized: "릴리스 노트 전체 보기", bundle: .wattMac),
                            systemImage: expanded ? "chevron.up" : "chevron.down"
                        )
                    }
                    .buttonStyle(.link)
                    .font(.callout.weight(.medium))
                }
            }
        }
    }

    @ViewBuilder
    private func marker(for kind: ReleaseNotes.Kind) -> some View {
        switch kind {
        case .bullet:
            Text("•")
                .font(.body.bold())
                .accessibilityHidden(true)
        case .number(let number):
            Text(verbatim: "\(number).")
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .fixedSize()
        case .heading, .paragraph:
            EmptyView()
        }
    }
}

private struct ManualDownload: View {
    var body: some View {
        if let url = URL(string: "https://github.com/ddarkr/WattMac/releases/latest") {
            Link(destination: url) {
                Label(String(localized: "GitHub에서 직접 다운로드", bundle: .wattMac), systemImage: "arrow.up.forward")
            }
        }
    }
}

private struct UpdateFeedback: View {
    let status: UpdateStatus

    var body: some View {
        if let message = status.message {
            HStack(spacing: 8) {
                if status.isBusy {
                    ProgressView().controlSize(.small).accessibilityHidden(true)
                }
                Text(message)
                    .font(Typography.annotation)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 10)
        }
    }
}

private extension UpdateRelease {
    var updateHeading: some View {
        Label {
            Text(String(localized: "WattMac \(version) 업데이트 가능", bundle: .wattMac))
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "arrow.down.circle.fill")
                .foregroundStyle(Ink.use)
        }
        .font(.headline)
    }
}

private extension UpdateStatus {
    var isBusy: Bool {
        self == .checking || self == .downloading || self == .installing
    }

    var checkTitle: String {
        self == .checkFailed
            ? String(localized: "다시 시도", bundle: .wattMac)
            : String(localized: "업데이트 확인", bundle: .wattMac)
    }

    var message: String? {
        switch self {
        case .idle: nil
        case .checking: String(localized: "업데이트 확인 중…", bundle: .wattMac)
        case .current: String(localized: "최신 버전입니다.", bundle: .wattMac)
        case .downloading: String(localized: "업데이트 다운로드 중…", bundle: .wattMac)
        case .installing: String(localized: "업데이트 설치 중…", bundle: .wattMac)
        case .checkFailed: String(localized: "업데이트를 확인하지 못했습니다.", bundle: .wattMac)
        case .installFailed: String(localized: "업데이트를 설치하지 못했습니다.", bundle: .wattMac)
        case .rolledBack: String(localized: "업데이트에 실패해 이전 버전으로 돌아갔습니다.", bundle: .wattMac)
        }
    }
}
