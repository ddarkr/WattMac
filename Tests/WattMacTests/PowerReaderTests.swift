import XCTest

@testable import WattMac

final class PowerReaderTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testSMCBatteryUsesLittleEndianSignedMilliunits() {
        let current = UInt32(UInt16(bitPattern: -1_500))
        XCTAssertEqual(SMC.decode(type: 0x7369_3136, size: 2, bits: current, battery: true), -1.5)
        XCTAssertEqual(SMC.decode(type: 0x7569_3136, size: 2, bits: 12_300, battery: true), 12.3)
        XCTAssertNil(SMC.decode(type: 0x666C_7420, size: 4, bits: Float.nan.bitPattern, battery: false))
        XCTAssertNil(SMC.decode(type: 0x666C_7420, size: 2, bits: 0, battery: false))
    }

    func testIdleAndMeasuredAdapterAreIndependentOfRating() {
        var registry = BatteryRegistry()
        let source: NSDictionary = [
            "ExternalConnected": true, "CurrentCapacity": 87, "CycleCount": 422,
            "IsCharging": false, "FullyCharged": false,
            "BatteryData": [
                "AppleRawCurrentCapacity": 5_860, "AppleRawMaxCapacity": 7_103, "DesignCapacity": 8_694
            ],
            "AdapterDetails": ["Watts": 67, "AdapterVoltage": 20_000, "Current": 3_350],
            "PowerTelemetryData": [
                "SystemVoltageIn": 19_391, "SystemCurrentIn": 2_000, "SystemLoad": 38_714, "SystemPowerIn": 38_714
            ],
            "AvgTimeToFull": 24
        ]
        let pack: NSDictionary = ["BatteryData": ["Temperature": 3_200]]
        let reading = registry.read(
            source, pack: pack, live: Reading(date: now, system: 28, input: 28, battery: 0)
        )
        XCTAssertEqual(reading.input, 28)
        XCTAssertEqual(reading.system, 28)
        XCTAssertEqual(reading.battery, 0)
        XCTAssertEqual(reading.ratedWatts, 67)
        XCTAssertEqual(reading.inputVolts, 19.391)
        XCTAssertEqual(reading.inputAmps, 2)
        XCTAssertEqual(reading.percent, 87)
        XCTAssertEqual(reading.isCharging, false)
        XCTAssertEqual(reading.fullyCharged, false)
        XCTAssertEqual(reading.temperature, 32)
        XCTAssertEqual(reading.remainingMAh, 5_860)
        XCTAssertEqual(reading.fullMAh, 7_103)
        XCTAssertEqual(reading.designMAh, 8_694)
        XCTAssertNil(reading.minutesToFull)
    }

    func testChargingAndAssistingOnAC() {
        var registry = BatteryRegistry()
        let source: NSDictionary = [
            "ExternalConnected": true, "Voltage": 12_000, "AvgTimeToFull": 65_535,
            "BatteryData": ["AppleRawCurrentCapacity": 2_000, "AppleRawMaxCapacity": 6_000]
        ]
        let charge = registry.read(source, pack: [:], live: Reading(date: now, input: 50, battery: 24))
        XCTAssertEqual(charge.system, 26)
        XCTAssertTrue(charge.estimatedSystem)
        XCTAssertEqual(charge.minutesToFull, 120)
        let assist = registry.read(source, pack: [:], live: Reading(date: now, system: 42, battery: -12))
        XCTAssertEqual(assist.input, 30)
        XCTAssertTrue(assist.estimatedInput)
        XCTAssertEqual(assist.minutesToEmpty, 120)
        XCTAssertNil(assist.minutesToFull)
    }

    func testDischargeIgnoresResidualAdapterAndDecodesUnsignedAmperage() {
        var registry = BatteryRegistry()
        let source: NSDictionary = [
            "ExternalConnected": false, "Voltage": 12_000,
            "InstantAmperage": NSNumber(value: UInt64(bitPattern: -1_500)),
            "AvgTimeToEmpty": 125, "AdapterDetails": ["Watts": 67]
        ]
        let reading = registry.read(source, pack: [:], live: Reading(date: now, input: 40))
        XCTAssertEqual(reading.battery, -18)
        XCTAssertEqual(reading.input, 0)
        XCTAssertEqual(reading.system, 18)
        XCTAssertEqual(reading.minutesToEmpty, 125)
        XCTAssertNil(reading.ratedWatts)
    }

    func testFreshnessIsPerRailAndColdStartHonorsUpdateTime() {
        var registry = BatteryRegistry()
        func sample(_ seconds: Double, count: Int) -> Reading {
            let source: NSDictionary = [
                "UpdateTime": now.timeIntervalSince1970, "ExternalConnected": true,
                "PowerTelemetryData": [
                    "SystemLoadAccumulatorCount": count, "SystemPowerInAccumulatorCount": 100,
                    "SystemLoad": 17_500, "SystemPowerIn": 27_500
                ]
            ]
            return registry.read(source, pack: [:], live: Reading(date: now.addingTimeInterval(seconds)))
        }
        XCTAssertEqual(sample(0, count: 1).input, 27.5)
        XCTAssertNil(sample(20, count: 1).system)
        let newLoad = sample(21, count: 2)
        XCTAssertEqual(newLoad.system, 17.5)
        XCTAssertNil(newLoad.input)
        registry = BatteryRegistry()
        XCTAssertNil(sample(120, count: 2).system)
    }

    func testNoDrawInferredFromNegotiatedLimitsOrMissingSensors() {
        var registry = BatteryRegistry()
        let source: NSDictionary = [
            "ExternalConnected": true, "AdapterDetails": ["Watts": 67, "Current": 3_350],
            "PowerOutDetails": [["PDPowermW": 15_000]]
        ]
        let reading = registry.read(source, pack: [:], live: Reading(date: now))
        XCTAssertNil(reading.system)
        XCTAssertNil(reading.input)
        XCTAssertNil(reading.inputAmps)
        XCTAssertNil(reading.battery)
        XCTAssertNil(reading.usb)
    }

    func testUSBUsesMeasuredMilliwattsOnlyWithoutDirectSensor() {
        var registry = BatteryRegistry()
        let source: NSDictionary = ["PowerOutDetails": [["Watts": 1_500], ["Watts": 2_250]]]
        XCTAssertEqual(registry.read(source, pack: [:], live: Reading(date: now)).usb, 3.75)
        XCTAssertEqual(registry.read(source, pack: [:], live: Reading(date: now, usb: 0.5)).usb, 0.5)
    }
}
