import SwiftUI

struct SignificantEnergyView: View {
    @StateObject private var controller = SignificantEnergyController()

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if controller.loading {
                Text("에너지 사용량 확인 중…")
            } else if let apps = controller.apps {
                if apps.isEmpty {
                    Text("에너지를 많이 사용하는 앱 없음")
                } else {
                    Text("에너지를 많이 사용하는 앱").accessibilityAddTraits(.isHeader)
                    ForEach(apps) { app in
                        Button {
                            controller.open(app)
                        } label: {
                            HStack(spacing: 7) {
                                Image(nsImage: controller.icon(for: app))
                                    .resizable().frame(width: 18, height: 18).accessibilityHidden(true)
                                Text(app.name).font(.body).foregroundStyle(.primary).lineLimit(1)
                                Spacer()
                                Image(systemName: "chevron.right").accessibilityHidden(true)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("활성 상태 보기에서 \(app.name) 에너지 사용량 보기")
                        .accessibilityHint("활성 상태 보기의 에너지 탭을 엽니다")
                    }
                    if controller.openFailed { Text("활성 상태 보기를 열 수 없습니다.") }
                }
            } else {
                Text("앱별 에너지 사용량을 불러올 수 없습니다.")
            }
        }
        .font(.callout.weight(.medium))
        .foregroundStyle(Ink.muted)
        .frame(maxWidth: .infinity, alignment: .leading)
        .task { await controller.load() }
    }
}
