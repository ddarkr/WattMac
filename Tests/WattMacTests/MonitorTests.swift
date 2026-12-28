import AppKit
import XCTest

@testable import WattMac

final class MonitorTests: XCTestCase {
    @MainActor
    func testInsideBatteryFillTracksPercentage() throws {
        for percent in [0.0, 58, 100] {
            let display = MenuDisplay(
                items: [.percent], styles: [.percent: .inside], reading: Reading(percent: percent)
            )
            let data = try XCTUnwrap(display.image.tiffRepresentation)
            let bitmap = try XCTUnwrap(NSBitmapImageRep(data: data))
            let scale = bitmap.pixelsWide / Int(display.image.size.width)
            // Sample above the digits, on either side of the 58% boundary.
            for x in [14, 17] {
                let pixel = try XCTUnwrap(bitmap.colorAt(x: x * scale, y: 3 * scale))
                XCTAssertEqual(pixel.alphaComponent > 0.5, percent == 100 || (percent == 58 && x == 14))
            }
        }
    }

    @MainActor
    func testInsidePercentageShowsChargingOnlyForPositiveBatteryPower() throws {
        func image(_ power: Double?) throws -> Data {
            let reading = Reading(connected: true, battery: power, percent: 90)
            let display = MenuDisplay(items: [.percent], styles: [.percent: .inside], reading: reading)
            return try XCTUnwrap(display.image.tiffRepresentation)
        }
        let paused = try image(0)
        XCTAssertNotEqual(try image(12), paused)
        XCTAssertEqual(try image(-3), paused)
        XCTAssertEqual(try image(nil), paused)
    }

    @MainActor
    func testBatteryWidthStaysFixedWhenValuesChange() {
        let samples = [
            Reading(), Reading(system: 9, input: 14, battery: 5, percent: 8),
            Reading(system: 24.6, input: 24.6, battery: 0, percent: 90),
            Reading(system: 123.4, input: 140, battery: -123.4, estimatedSystem: true, percent: 100)
        ]
        for reading in samples {
            let icon = MenuDisplay(items: [.percent], styles: [.percent: .icon], reading: reading)
            XCTAssertEqual(icon.image.size.width, 26)
            for metric in [MenuMetric.percent, .system, .input, .battery] {
                let display = MenuDisplay(items: [metric], styles: [metric: .inside], reading: reading)
                XCTAssertEqual(display.image.size.width, 30)
            }
        }
    }

    @MainActor
    func testMenuStylesSurviveReorderingAndReload() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(["system", "percent"], forKey: "menuItems")
        let preferences = Preferences(defaults: defaults)
        XCTAssertEqual(preferences.menuItems, [.system, .percent])
        preferences.menuStyles = [.system: .value, .percent: .inside]
        let settings = SettingsController(model: MonitorController(prefs: preferences), prefs: preferences)
        settings.moveMetric(.percent, to: 0)
        let restored = Preferences(defaults: defaults)
        XCTAssertEqual(restored.menuItems, [.percent, .system])
        XCTAssertEqual(restored.menuStyles, [.percent: .inside, .system: .value])
        let display = MenuDisplay(
            items: restored.menuItems, styles: restored.menuStyles, reading: Reading(system: 15.5, percent: 81)
        )
        let percent = String(localized: "배터리 잔량", bundle: .wattMac)
        let system = String(localized: "Mac 소비 전력", bundle: .wattMac)
        XCTAssertEqual(display.labels, ["\(percent) \(81.formatted())%", "\(system) \(watts(15.5))"])
    }

    @MainActor
    func testMenuMovesShiftInterveningRowsAndIgnoreStaleDestinations() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = Preferences(defaults: defaults)
        let settings = SettingsController(model: MonitorController(prefs: prefs), prefs: prefs)
        prefs.menuItems = [.system, .input, .battery, .percent]

        settings.moveMetric(.system, to: 3)
        XCTAssertEqual(prefs.menuItems, [.input, .battery, .percent, .system])
        settings.moveMetric(.percent, to: 0)
        XCTAssertEqual(prefs.menuItems, [.percent, .input, .battery, .system])

        settings.moveMetric(.temperature, to: 1)
        settings.moveMetric(.input, to: -1)
        settings.moveMetric(.battery, to: 4)
        settings.moveMetric(.system, to: 3)
        XCTAssertEqual(Preferences(defaults: defaults).menuItems, [.percent, .input, .battery, .system])
    }

    @MainActor
    func testMenuSelectionRejectsDuplicatesAndKeepsLastMetric() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = Preferences(defaults: defaults)
        let settings = SettingsController(model: MonitorController(prefs: prefs), prefs: prefs)
        prefs.menuItems = [.percent]
        prefs.menuStyles = [.percent: .inside]

        settings.setMetric(.percent, enabled: false)
        XCTAssertEqual(prefs.menuItems, [.percent])
        settings.setMetric(.input, enabled: true)
        settings.setMetric(.input, enabled: true)
        XCTAssertEqual(prefs.menuItems, [.percent, .input])
        XCTAssertEqual(settings.availableMetrics, [.system, .battery, .temperature])
        settings.setMetric(.percent, enabled: false)
        XCTAssertEqual(prefs.menuItems, [.input])
        XCTAssertTrue(settings.availableMetrics.contains(.percent))
        settings.setMetric(.percent, enabled: true)
        let restored = Preferences(defaults: defaults)
        XCTAssertEqual(restored.menuItems, [.input, .percent])
        XCTAssertEqual(restored.menuStyles[.percent], .inside)
    }

    @MainActor
    func testPopoverSectionsPersistIndependentlyOfGraphs() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let keys: [ReferenceWritableKeyPath<Preferences, Bool>] = [
            \.showPowerStatus, \.showFullCharge, \.showPowerMode, \.showEnergyApps, \.showBatterySettings
        ]
        let prefs = Preferences(defaults: defaults)
        prefs.showFlow = true
        prefs.showGraph = true
        prefs.showBattery = true
        for key in keys {
            prefs[keyPath: key] = false
            let restored = Preferences(defaults: defaults)
            XCTAssertEqual(keys.filter { !restored[keyPath: $0] }, [key])
            XCTAssertTrue(restored.showFlow && restored.showGraph && restored.showBattery)
            prefs[keyPath: key] = true
        }
    }

    func testLoadDropAlignsSystemWithChipIntervalWithoutAveragingAcrossGaps() {
        let start = Date(timeIntervalSinceReferenceDate: 500)
        let high = Reading(date: start, connected: true, system: 36, input: 36, battery: 0, display: 4)
        var low = Reading(
            date: start.addingTimeInterval(2), connected: true, system: 8, input: 8, battery: 0, cpu: 18, display: 2
        )
        let aligned = low.intervalReading(since: high, interval: 2)
        XCTAssertEqual(aligned.system, 22)
        XCTAssertEqual(aligned.input, 22)
        XCTAssertEqual(aligned.other, 1)
        XCTAssertEqual(low.system, 8)
        low.connected = false
        XCTAssertEqual(low.intervalReading(since: high, interval: 2).system, 8)
        low.connected = true
        low.date = start.addingTimeInterval(60)
        XCTAssertEqual(low.intervalReading(since: high, interval: 2).system, 8)
    }

    func testOverlappingWindowsAndSleepTakePrecedenceOverMenuPreference() {
        var state = SamplingState(menuInterval: 10, dashboard: true, popover: true)
        XCTAssertEqual(state.interval, 1)
        XCTAssertTrue(state.includeApps)

        state.screenOff = true
        XCTAssertGreaterThan(state.interval ?? 0, state.menuInterval)
        XCTAssertFalse(state.includeApps)
        state.sleeping = true
        state.screenOff = false
        XCTAssertNil(state.deadline(after: nil, previousInterval: 1, now: .now))
        XCTAssertFalse(state.includeApps)

        state.sleeping = false
        XCTAssertTrue(state.includeApps)
        state.dashboard = false
        XCTAssertEqual(state.interval, 2)
        XCTAssertFalse(state.includeApps)
        state.popover = false
        XCTAssertEqual(state.interval, 10)
    }

    func testClosingDashboardFinishesShortIntervalBeforeSlowingDown() {
        let state = SamplingState(menuInterval: 60)
        let last = ContinuousClock.now
        let first = state.deadline(after: last, previousInterval: 1, now: last.advanced(by: .milliseconds(350)))
        XCTAssertEqual(first, last.advanced(by: .seconds(1)))
        let next = state.deadline(after: first, previousInterval: 60, now: last.advanced(by: .seconds(2)))
        XCTAssertEqual(next, last.advanced(by: .seconds(61)))
    }

    func testOpeningDashboardUsesElapsedTimeWithoutBurstOrCatchUp() {
        let state = SamplingState(menuInterval: 5, dashboard: true)
        let last = ContinuousClock.now
        let early = last.advanced(by: .milliseconds(50))
        XCTAssertEqual(
            state.deadline(after: last, previousInterval: 5, now: early), last.advanced(by: .seconds(1))
        )
        let late = last.advanced(by: .seconds(12))
        XCTAssertEqual(state.deadline(after: last, previousInterval: 5, now: late), late)
        XCTAssertEqual(state.deadline(after: nil, previousInterval: 5, now: late), late)
    }
}
