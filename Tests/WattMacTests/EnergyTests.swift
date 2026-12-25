import XCTest

@testable import WattMac

final class EnergyTests: XCTestCase {
    func testPackageCounterRequiresFreshSamples() throws {
        let name = "Package Energy"
        let domain = try XCTUnwrap(EnergyDomain(channel: name))
        var counters = [name: try XCTUnwrap(EnergyCounter(unit: "nJ"))]
        let sample = [domain: [name: Int64(40_000_000_000)]]
        XCTAssertNil(counters.power([domain: [name: 0]], at: 0, system: 30)[.chip])
        XCTAssertEqual(counters.power(sample, at: 2, system: 30)[.chip], 20)
        XCTAssertNil(counters.power(sample, at: 4, system: 30)[.chip])
    }

    func testFrozenSourceDoesNotInventIdleOrSpikeWhenItResumes() throws {
        let counter = try XCTUnwrap(EnergyCounter(unit: "J"))
        var counters = ["DIE_0_CPU Energy": counter, "DIE_1_CPU Energy": counter, "ANE": counter, "ANE0": counter]
        let start: [EnergyDomain: [String: Int64]] = [
            .cpu: ["DIE_0_CPU Energy": 1, "DIE_1_CPU Energy": 10], .ane: ["ANE": 0, "ANE0": 0]
        ]
        XCTAssertTrue(counters.power(start, at: 0, system: nil).isEmpty)
        XCTAssertTrue(counters.power(start, at: 2, system: nil).isEmpty)
        var end = start
        end[.cpu] = ["DIE_0_CPU Energy": 5, "DIE_1_CPU Energy": 18]
        end[.ane] = ["ANE": 4, "ANE0": 4]
        XCTAssertEqual(counters.power(end, at: 4, system: nil), [.cpu: 3, .ane: 1])
        end[.cpu] = ["DIE_0_CPU Energy": 7, "DIE_1_CPU Energy": 22]
        XCTAssertEqual(counters.power(end, at: 6, system: nil), [.cpu: 3, .ane: 0])
    }

    func testDCSDeltaIsSeparateFromDRAMAndUnavailableWhenFrozen() throws {
        let counter = try XCTUnwrap(EnergyCounter(unit: "nJ"))
        var counters = ["CPU Energy": counter, "DRAM": counter, "DCS": counter, "DCS0": counter]
        var sample: [EnergyDomain: [String: Int64]] = [
            .cpu: ["CPU Energy": 0], .memory: ["DRAM": 0], .dcs: ["DCS": 0, "DCS0": 0]
        ]
        XCTAssertNil(counters.power(sample, at: 0, system: nil)[.dcs])
        sample[.cpu] = ["CPU Energy": 1_000_000_000]
        XCTAssertEqual(counters.power(sample, at: 1, system: nil), [.cpu: 1])
        sample[.memory] = ["DRAM": 2_000_000_000]
        sample[.dcs] = ["DCS": 8_000_000_000, "DCS0": 8_000_000_000]
        XCTAssertEqual(counters.power(sample, at: 2, system: nil), [.memory: 1, .dcs: 4])
        sample[.dcs] = nil
        XCTAssertNil(counters.power(sample, at: 3, system: nil)[.dcs])
        sample[.dcs] = [:]
        XCTAssertNil(counters.power(sample, at: 4, system: nil)[.dcs])
    }

    func testDCSCountsEachDieOnce() throws {
        let counter = try XCTUnwrap(EnergyCounter(unit: "J"))
        var counters = ["DIE_0_DCS": counter, "DIE_0_DCS0": counter, "DIE_1_DCS0": counter]
        let start: [String: Int64] = ["DIE_0_DCS": 0, "DIE_0_DCS0": 0, "DIE_1_DCS0": 0]
        let end: [String: Int64] = ["DIE_0_DCS": 3, "DIE_0_DCS0": 3, "DIE_1_DCS0": 5]
        XCTAssertNil(counters.power([.dcs: start], at: 0, system: nil)[.dcs])
        XCTAssertEqual(counters.power([.dcs: end], at: 2, system: nil)[.dcs], 4)
    }

    func testCounterUnitsAndPrecision() throws {
        let scales: [(String, Int64)] = [("J", 1), ("mJ", 1_000), ("uJ", 1_000_000), ("nJ", 1_000_000_000)]
        for (unit, scale) in scales {
            var counter = try XCTUnwrap(EnergyCounter(unit: unit))
            let start = Int64.max - 3 * scale
            XCTAssertNil(counter.watts(start, at: 10, allowIdle: false, system: nil))
            let result = counter.watts(Int64.max, at: 11.5, allowIdle: false, system: nil)
            XCTAssertEqual(try XCTUnwrap(result), 2, accuracy: 1e-9)
        }
        XCTAssertNil(EnergyCounter(unit: "mW"))
    }

    func testFrozenCounterCoversFullElapsedWindow() throws {
        var counter = try XCTUnwrap(EnergyCounter(unit: "mJ"))
        for time in [1.0, 3.0, 6.0] {
            XCTAssertNil(counter.watts(1_000, at: time, allowIdle: false, system: 8))
        }
        XCTAssertEqual(counter.watts(21_000, at: 11, allowIdle: false, system: 8), 2)
        XCTAssertNil(counter.watts(800_000, at: 12, allowIdle: false, system: 8))
        XCTAssertEqual(counter.watts(804_000, at: 14, allowIdle: false, system: 8), 2)
    }

    func testIdleResetAndInvalidSamples() throws {
        var counter = try XCTUnwrap(EnergyCounter(unit: "J"))
        XCTAssertNil(counter.watts(100, at: 1, allowIdle: true, system: nil))
        XCTAssertEqual(counter.watts(100, at: 2, allowIdle: true, system: nil), 0)
        XCTAssertEqual(counter.watts(102, at: 3, allowIdle: true, system: nil), 2)
        XCTAssertNil(counter.watts(2, at: 4, allowIdle: true, system: nil))
        XCTAssertNil(counter.watts(4, at: 4, allowIdle: true, system: nil))
        XCTAssertNil(counter.watts(-1, at: 5, allowIdle: true, system: nil))
        XCTAssertNil(counter.watts(10, at: 6, allowIdle: true, system: nil))
    }

    func testChannelsIgnoreSubcomponents() {
        XCTAssertEqual(EnergyDomain(channel: "DIE_0_CPU Energy"), .cpu)
        XCTAssertEqual(EnergyDomain(channel: "GPU Energy"), .gpu)
        XCTAssertEqual(EnergyDomain(channel: "DIE_1_ANE0"), .ane)
        XCTAssertEqual(EnergyDomain(channel: "DRAM1"), .memory)
        XCTAssertEqual(EnergyDomain(channel: "DCS"), .dcs)
        XCTAssertEqual(EnergyDomain(channel: "DCS0"), .dcs)
        XCTAssertEqual(EnergyDomain(channel: "DIE_1_DCS0"), .dcs)
        XCTAssertNil(EnergyDomain(channel: "DCS0 RD"))
        XCTAssertNil(EnergyDomain(channel: "DIE_0_DCS WR0"))
        XCTAssertNil(EnergyDomain(channel: "GPU SRAM0"))
        XCTAssertNil(EnergyDomain(channel: "DRAM RD"))
        XCTAssertNil(EnergyDomain(channel: "PACC0_CPU"))
    }

    func testAppPercentUsesOneCoreAndRejectsRecycledPID() {
        let previous = AppUsage.Counter(start: 100, cpu: 30, time: 200)
        XCTAssertEqual(AppUsage.Counter(start: 100, cpu: 330, time: 400).percent(since: previous), 150)
        XCTAssertNil(AppUsage.Counter(start: 250, cpu: 60, time: 400).percent(since: previous))
        XCTAssertNil(AppUsage.Counter(start: 100, cpu: 20, time: 400).percent(since: previous))
        XCTAssertNil(AppUsage.Counter(start: 100, cpu: 30, time: 400).percent(since: previous))
    }
}
