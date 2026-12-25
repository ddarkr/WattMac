import XCTest

@testable import WattMac

final class FlowTests: XCTestCase {
    func testBatteryModeChangesKeepSupplyAndLoadAtTheSameEndpoint() {
        let start = Date(timeIntervalSinceReferenceDate: 500)
        for (old, new) in [(13.0, 0.0), (0.0, -8.0), (-8.0, 13.0)] {
            let previous = Reading(date: start, connected: true, system: 50, input: 50 + old, battery: old)
            let current = Reading(
                date: start.addingTimeInterval(1), connected: true, system: 20, input: 20 + new, battery: new, cpu: 5
            )
            let aligned = current.intervalReading(since: previous, interval: 1)
            XCTAssertEqual(aligned.system, 20)
            XCTAssertEqual(aligned.input, 20 + new)
            XCTAssertEqual(aligned.battery, new)
            XCTAssertNil(PowerFlow(aligned).measuredGap)
        }
    }

    func testReturningSensorDoesNotPairLiveInputWithMeanLoad() {
        let start = Date(timeIntervalSinceReferenceDate: 500)
        let previous = Reading(date: start, connected: true, system: 50, battery: 0)
        let current = Reading(
            date: start.addingTimeInterval(1), connected: true, system: 20, input: 20, battery: 0, cpu: 5
        )
        let aligned = current.intervalReading(since: previous, interval: 1)
        XCTAssertEqual(aligned.system, 20)
        XCTAssertEqual(aligned.input, 20)
    }

    func testMeasuredGapPreservesBothSidesOfTheFlow() {
        let flow = PowerFlow(Reading(connected: true, system: 42.5, input: 34.6, battery: 0, cpu: 12))
        let gap = watts(7.9)
        XCTAssertEqual(watts(flow.measuredGap), gap)
        XCTAssertTrue(flow.mac.detail?.contains(gap) == true)
        XCTAssertEqual(flow.supply, 34.6)
        XCTAssertEqual(flow.demand, 42.5)
        XCTAssertNil(flow.inputMessage)
        XCTAssertNil(flow.outputMessage)
        XCTAssertEqual(PowerFlow(Reading(connected: true, system: 20, input: 38, battery: 10)).measuredGap, 8)
        XCTAssertEqual(PowerFlow(Reading(connected: true, system: 38, input: 22, battery: -8)).measuredGap, 8)
        XCTAssertEqual(PowerFlow(Reading(connected: false, system: 15, input: 21, battery: -11)).measuredGap, 4)
    }

    func testGapOmitsNoiseAndIncompleteOrDerivedMeasurements() {
        let smallGap = PowerFlow(Reading(system: 5, input: 4.2, battery: 0))
        XCTAssertNil(smallGap.measuredGap)
        XCTAssertNil(smallGap.mac.detail)
        XCTAssertNil(PowerFlow(Reading(system: 50, input: 48, battery: 0)).measuredGap)
        XCTAssertNil(PowerFlow(Reading(connected: true, system: 20, battery: -4)).measuredGap)
        XCTAssertNil(PowerFlow(Reading(system: 20, input: 30)).measuredGap)
        XCTAssertNil(PowerFlow(Reading(system: 20, input: 30, battery: 0, estimatedInput: true)).measuredGap)
        XCTAssertNil(PowerFlow(Reading(system: 20, input: 30, battery: 0, estimatedSystem: true)).measuredGap)
    }

    func testChargeSplitsAdapterWithoutChangingMeasuredLoad() {
        let flow = PowerFlow(Reading(connected: true, system: 33.5, input: 46, battery: 13))
        XCTAssertEqual(flow.charge, 13)
        XCTAssertEqual(flow.feed, 33)
        XCTAssertEqual(flow.drain, 0)
        XCTAssertEqual(flow.demand, 33.5)
        XCTAssertEqual(flow.adapter.value, 46)
    }

    func testBatteryAssistMergesTwoSources() {
        let flow = PowerFlow(Reading(connected: true, system: 38, input: 30, battery: -8))
        XCTAssertEqual(flow.drain, 8)
        XCTAssertEqual(flow.charge, 0)
        XCTAssertEqual(flow.supply, 38)
        XCTAssertEqual(flow.battery.value, -8)
    }

    func testDisconnectedAdapterDoesNotFeedMac() {
        let flow = PowerFlow(Reading(connected: false, system: 11, input: 30, battery: -11))
        XCTAssertNil(flow.adapter.value)
        XCTAssertEqual(flow.feed, 0)
        XCTAssertEqual(flow.supply, 11)
        XCTAssertNil(flow.inputMessage)
    }

    func testRestingBatteryIsNotAnUnknownBattery() {
        var reading = Reading(connected: true, system: 18, input: 18, battery: 0)
        let resting = PowerFlow(reading)
        XCTAssertEqual(resting.battery.value, 0)
        XCTAssertEqual(resting.feed, 18)
        XCTAssertEqual(resting.drain, 0)
        XCTAssertEqual(resting.charge, 0)
        reading.battery = nil
        let unknown = PowerFlow(reading)
        XCTAssertNil(unknown.battery.value)
        XCTAssertNotNil(unknown.inputMessage)
    }

    func testResidualIncludesOnlyUnassignedPower() {
        var reading = Reading(system: 32, cpu: 5, gpu: 4, ane: 0.5, memory: 2, display: 6, usb: 3)
        XCTAssertEqual(reading.soc, 11.5)
        XCTAssertEqual(reading.other, 11.5)
        XCTAssertNil(PowerFlow(reading).outputMessage)
        reading.usb = nil
        XCTAssertEqual(reading.other, 14.5)
        reading.memory = nil
        XCTAssertEqual(reading.soc, 9.5)
        XCTAssertEqual(reading.other, 16.5)
    }

    func testDCSCountsOnceAndMissingDCSMakesChipPartial() {
        var reading = Reading(system: 20, cpu: 5, gpu: 1, ane: 0, memory: 2, display: 3, usb: 1, dcs: 4)
        XCTAssertEqual(reading.soc, 12)
        XCTAssertEqual(reading.other, 4)
        XCTAssertEqual(PowerFlow(reading).loads.first?.title, "SoC")
        reading.dcs = nil
        XCTAssertEqual(reading.soc, 8)
        XCTAssertEqual(reading.other, 8)
        XCTAssertEqual(PowerFlow(reading).loads.first?.title, String(localized: "SoC 일부", bundle: .wattMac))
    }

    func testChipRemainderIsPartOfPackageNotAnAdditionalLoad() {
        var reading = Reading(
            system: 40, cpu: 10, gpu: 4, ane: 0, memory: 2, display: 3, usb: 2, dcs: 4, packageWatts: 24
        )
        XCTAssertEqual(reading.chipRemainder, 4)
        XCTAssertEqual(PowerFlow(reading).loads.first?.value, 24)
        XCTAssertEqual(reading.other, 11)
        for invalid in [19.0, 36, 80, .nan] {
            reading.packageWatts = invalid
            XCTAssertNil(reading.chipRemainder)
            XCTAssertEqual(reading.other, 15)
        }
        reading.packageWatts = 24
        reading.gpu = nil
        XCTAssertNil(reading.chipRemainder)
        XCTAssertEqual(reading.soc, 16)
    }

    func testOnlyMeasuredUSBPowerReducesResidual() {
        var reading = Reading(system: 20, cpu: 5, usb: 2)
        XCTAssertEqual(reading.other, 13)
        XCTAssertEqual(PowerFlow(reading).loads.first { $0.title == "USB" }?.value, 2)
        reading.usb = nil
        XCTAssertEqual(reading.other, 15)
        XCTAssertNil(PowerFlow(reading).loads.first { $0.title == "USB" }?.value)
    }

    func testResidualToleratesOnlyOverrunsBelowHalfADisplayedUnit() {
        var reading = Reading(system: 10, cpu: 8, display: 2.04)
        XCTAssertEqual(watts(reading.other), watts(0))
        XCTAssertNil(PowerFlow(reading).outputMessage)
        reading.display = 2.05
        XCTAssertNil(reading.other)
        XCTAssertNotNil(PowerFlow(reading).outputMessage)
    }

    func testNoFabricatedResidualForStalledOrMissingCounters() {
        var reading = Reading(system: 17, gpu: 2, ane: 0, memory: 1, usb: 0)
        XCTAssertNil(reading.soc)
        XCTAssertNil(reading.other)
        XCTAssertNotNil(PowerFlow(reading).outputMessage)
        reading.cpu = 0
        XCTAssertNil(reading.soc)
        XCTAssertNil(reading.other)
        reading.display = 3
        XCTAssertEqual(reading.other, 14)
        reading.system = nil
        XCTAssertNil(reading.other)
        XCTAssertNotNil(PowerFlow(reading).outputMessage)
    }

    func testContradictorySensorsAreNotScaledToFit() {
        var reading = Reading(system: 10, input: 6, battery: 8, cpu: 8, display: 5)
        let flow = PowerFlow(reading)
        XCTAssertNil(reading.other)
        XCTAssertNotNil(flow.outputMessage)
        XCTAssertEqual(flow.battery.value, 8)
        XCTAssertEqual(flow.charge, 0)
        XCTAssertEqual(flow.feed, 0)
        reading.system = 13
        XCTAssertEqual(reading.other, 0)
    }

    func testEstimatedReadingsAndMissingPowerRemainDistinct() {
        let flow = PowerFlow(
            Reading(system: 14, input: 22, battery: 8, estimatedSystem: true, estimatedInput: true)
        )
        XCTAssertTrue(flow.mac.estimated)
        XCTAssertTrue(flow.adapter.estimated)
        XCTAssertEqual(watts(nil), "—")
        let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(1))
        XCTAssertEqual(watts(0), 0.0.formatted(format) + " W")
        XCTAssertEqual(watts(-3.21), (-3.2).formatted(format) + " W")
    }

    func testHealthUsesRealCapacities() {
        XCTAssertEqual(Reading(designMAh: 6000, fullMAh: 5700).health, 95)
        XCTAssertNil(Reading(designMAh: 0, fullMAh: 5700).health)
        XCTAssertNil(Reading(designMAh: 6000).health)
    }
}
