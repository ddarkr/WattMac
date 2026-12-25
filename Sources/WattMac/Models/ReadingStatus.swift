extension Reading {
    var connectionStatus: String {
        switch connected {
        case true: "어댑터 연결됨"
        case false: "배터리 사용 중"
        case nil: "전원 상태 확인 불가"
        }
    }

    var batteryStatus: String {
        guard let battery else { return "상태 확인 불가" }
        if battery > 0 { return "충전 중" }
        return battery < 0 ? "방전 중" : "대기 중"
    }

    var powerStatus: String {
        guard connected == true, battery != nil else { return connectionStatus }
        return "어댑터 연결 · 배터리 \(batteryStatus)"
    }
}
