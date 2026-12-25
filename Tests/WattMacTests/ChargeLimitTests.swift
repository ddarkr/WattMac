import XCTest

@testable import WattMac

final class ChargeLimitTests: XCTestCase {
    @MainActor
    func testOlderOSAndUnsupportedHardwareDisableChanges() async {
        let older = ChargeLimit(version: .init(majorVersion: 26, minorVersion: 3, patchVersion: 1))
        let state = await older.update()
        XCTAssertEqual(state, .unsupported)
        XCTAssertEqual(ChargeLimit.update(nil, to: 85), .unsupported)
        let client = TestChargeClient(clientName: "Test")
        client.supported = false
        XCTAssertEqual(ChargeLimit.update(client, to: 85), .unsupported)
        XCTAssertTrue(client.writes.isEmpty)
    }

    func testTrackSnapsToNearestTickAndClampsDragsOutsideRail() {
        let points: [CGFloat] = [-12, 8, 31, 32, 103, 150.5, 198, 225]
        XCTAssertEqual(
            points.map { ChargeLimitTrack.step(at: $0, spacing: 47.5, steps: 4) },
            [0, 0, 0, 1, 2, 3, 4, 4]
        )
        XCTAssertEqual(ChargeLimitTrack.step(at: 220, spacing: 95, steps: 2), 2)
    }

    func testOnlyOfferedChangesAreSentAndDisplayedValueComesFromSystem() {
        let client = TestChargeClient(clientName: "Test")
        let initial = ChargeLimit.State.ready(levels: [80, 90, 100], current: 90, policy: .manual(90))
        XCTAssertEqual(ChargeLimit.update(client), initial)
        XCTAssertEqual(ChargeLimit.update(client, to: 90), initial)
        XCTAssertEqual(ChargeLimit.update(client, to: 85), .unavailable)
        XCTAssertTrue(client.writes.isEmpty)
        client.ignoreWrite = true
        XCTAssertEqual(ChargeLimit.update(client, to: 80), initial)
        client.ignoreWrite = false
        XCTAssertEqual(ChargeLimit.update(client, to: 100), .ready(levels: [80, 90, 100], current: 100))
        XCTAssertEqual(client.writes, [80, 100])
    }

    func testOneTimeChargingPreservesLimitAndRechecksPolicy() {
        let client = TestChargeClient(clientName: "Test")
        let policy = ChargeLimit.update(client).policy
        XCTAssertEqual(policy, .manual(90))
        XCTAssertTrue(ChargeLimit.chargeToFull(client, expected: policy))
        XCTAssertEqual(client.overrides, [.manual(90)])
        XCTAssertEqual(ChargeLimit.update(client).policy, .temporary)
        XCTAssertFalse(ChargeLimit.chargeToFull(client, expected: policy))
        client.mode = 0
        client.current = 100
        client.allowed = true
        XCTAssertFalse(ChargeLimit.chargeToFull(client, expected: policy))
        XCTAssertTrue(ChargeLimit.chargeToFull(client, expected: .optimized))
        XCTAssertEqual(client.overrides, [.manual(90), .optimized])
        XCTAssertFalse(ChargeLimit.chargeToFull(client, expected: .optimized))
        XCTAssertTrue(client.writes.isEmpty)
    }

    func testStatusFollowsMeasuredPowerBeforeSystemChargingFlag() {
        let policy = ChargePolicy.manual(90)
        let discharging = String(localized: "방전 중", bundle: .wattMac)
        let charging = String(localized: "\(90)%까지 충전 중", bundle: .wattMac)
        let waiting = String(localized: "충전 대기 중", bundle: .wattMac)
        var reading = Reading(connected: true, isCharging: true, battery: -14.8, percent: 74)
        XCTAssertEqual(policy.status(reading), discharging)
        XCTAssertEqual(ChargePolicy.optimized.status(reading), discharging)
        reading.isCharging = false
        reading.battery = 6.7
        XCTAssertEqual(policy.status(reading), charging)
        reading.battery = nil
        XCTAssertEqual(ChargePolicy.optimized.status(reading), waiting)
        reading.isCharging = true
        XCTAssertEqual(policy.status(reading), charging)
        reading.battery = 0
        XCTAssertEqual(ChargePolicy.optimized.status(reading), waiting)
    }

    func testChargePolicyAndFullChargeEligibility() {
        let policy = ChargePolicy.manual(90)
        var reading = Reading(connected: true, isCharging: false, battery: 0, percent: 85)
        XCTAssertEqual(policy.status(reading), String(localized: "\(90)% 한도까지 충전됨", bundle: .wattMac))
        XCTAssertTrue(policy.canChargeToFull(reading))
        XCTAssertEqual(ChargePolicy.optimized.status(reading), String(localized: "충전 대기 중", bundle: .wattMac))
        XCTAssertFalse(ChargePolicy.temporary.canChargeToFull(reading))
        reading.isCharging = true
        reading.battery = 6.7
        XCTAssertEqual(policy.status(reading), String(localized: "\(90)%까지 충전 중", bundle: .wattMac))
        XCTAssertFalse(ChargePolicy.optimized.canChargeToFull(reading))
        reading.connected = false
        XCTAssertFalse(policy.canChargeToFull(reading))
        reading.connected = true
        reading.fullyCharged = true
        reading.battery = 0
        XCTAssertFalse(policy.canChargeToFull(reading))
        XCTAssertEqual(policy.status(reading), String(localized: "완전히 충전됨", bundle: .wattMac))
    }
}

private final class TestChargeClient: NSObject, SmartChargeClient {
    var supported = true
    var ignoreWrite = false
    var writes: [UInt8] = []
    var current: UInt8 = 90
    var mode: UInt = 1
    var allowed = false
    var overrides: [ChargePolicy] = []

    init(clientName _: NSString) { super.init() }
    func isMCLSupported() -> Bool { supported }
    func availableChargeLimitsWithError(_: NSErrorPointer) -> [NSNumber]? { [80, 90, 100] }
    func getMCLLimitWithError(_: NSErrorPointer) -> UInt8 { current }
    func isMCLCurrentlyEnabled(_: NSErrorPointer) -> UInt { mode }
    func smartChargingUIState(
        _: UnsafeMutablePointer<UInt>, chargeLimit _: UnsafeMutablePointer<UInt>,
        chargingOverrideAllowed: UnsafeMutablePointer<Bool>, withError _: NSErrorPointer
    ) -> Bool {
        chargingOverrideAllowed.pointee = allowed
        return true
    }
    func temporarilyDisableMCL(_: NSErrorPointer) -> Bool {
        overrides.append(.manual(Int(current)))
        mode = 3
        return true
    }
    func temporarilyEnableCharging(_: NSErrorPointer) -> Bool {
        overrides.append(.optimized)
        allowed = false
        return true
    }
    func setMCLLimit(_ limit: UInt8, error _: NSErrorPointer) -> Bool {
        writes.append(limit)
        if !ignoreWrite { current = limit }
        return true
    }
}
