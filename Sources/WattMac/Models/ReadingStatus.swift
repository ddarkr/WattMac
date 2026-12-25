import Foundation

extension Reading {
    var connectionStatus: String {
        switch connected {
        case true: String(localized: "어댑터 연결됨", bundle: .wattMac)
        case false: String(localized: "배터리 사용 중", bundle: .wattMac)
        case nil: String(localized: "전원 상태 확인 불가", bundle: .wattMac)
        }
    }

    var batteryStatus: String {
        guard let battery else { return String(localized: "상태 확인 불가", bundle: .wattMac) }
        if battery > 0 { return String(localized: "충전 중", bundle: .wattMac) }
        if battery < 0 { return String(localized: "방전 중", bundle: .wattMac) }
        return String(localized: "대기 중", bundle: .wattMac, comment: "Battery power is zero.")
    }

    var powerStatus: String {
        guard connected == true, let battery else { return connectionStatus }
        if battery > 0 { return String(localized: "어댑터 연결 · 배터리 충전 중", bundle: .wattMac) }
        if battery < 0 { return String(localized: "어댑터 연결 · 배터리 방전 중", bundle: .wattMac) }
        return String(localized: "어댑터 연결 · 배터리 대기 중", bundle: .wattMac)
    }
}
