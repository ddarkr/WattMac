import XCTest

@testable import WattMac

final class PowerModeTests: XCTestCase {
    func testOnlyActiveSourceCanChange() throws {
        let custom = "Battery Power:\n powermode 1\nAC Power:\n powermode 2\nUPS Power:\n powermode 0"
        let adapterCaps = "Capabilities for AC Power:\n lowpowermode\n highpowermode"
        let battery = "Capabilities for Battery Power:\n lowpowermode"
        let adapter = try XCTUnwrap(PowerModeSettings(connected: true, custom: custom, capabilities: adapterCaps))
        XCTAssertEqual(adapter.current, .high)
        XCTAssertEqual(adapter.arguments(for: .automatic), ["-c", "powermode", "0"])
        XCTAssertEqual(adapter.arguments(for: .high), ["-c", "powermode", "2"])
        let portable = try XCTUnwrap(PowerModeSettings(connected: false, custom: custom, capabilities: battery))
        XCTAssertEqual(portable.current, .low)
        XCTAssertEqual(portable.arguments(for: .low), ["-b", "powermode", "1"])
        XCTAssertNil(portable.arguments(for: .high))
        XCTAssertNil(PowerModeSettings(connected: false, custom: custom, capabilities: adapterCaps))
        XCTAssertNil(PowerModeSettings(connected: true, custom: "AC Power:\n powermode 7", capabilities: adapterCaps))
    }

    func testLegacyModesResetTheOtherSwitchOnlyWhenAvailable() throws {
        let single = "AC Power:\n lowpowermode 0"
        let cap = "Capabilities for AC Power:\n lowpowermode\n highpowermode"
        let low = try XCTUnwrap(PowerModeSettings(connected: true, custom: single, capabilities: cap))
        XCTAssertNil(low.arguments(for: .high))
        XCTAssertEqual(low.arguments(for: .low), ["-c", "lowpowermode", "1"])
        let combined = single + "\n highpowermode 1"
        let both = try XCTUnwrap(PowerModeSettings(connected: true, custom: combined, capabilities: cap))
        XCTAssertEqual(both.current, .high)
        XCTAssertEqual(both.arguments(for: .low), ["-c", "lowpowermode", "1", "highpowermode", "0"])
    }
}
