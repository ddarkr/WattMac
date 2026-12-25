import Foundation
import ObjectiveC

actor ChargeLimit {
    static let shared = ChargeLimit()

    enum State: Equatable, Sendable {
        case unsupported, unavailable
        case ready(levels: [Int], current: Int, policy: ChargePolicy = .normal)

        var policy: ChargePolicy {
            if case let .ready(_, _, policy) = self { return policy }
            return .normal
        }
    }

    // PowerUI is private. Check the Objective-C ABI before calling it on a new OS.
    private static func makeClient() -> SmartChargeClient? {
        #if arch(arm64)
            guard Bundle(path: "/System/Library/PrivateFrameworks/PowerUI.framework")?.load() == true,
                  let type = NSClassFromString("PowerUISmartChargeClient")
            else { return nil }
            let methods = [
                "initWithClientName:": "@24@0:8@16", "isMCLSupported": "B16@0:8",
                "availableChargeLimitsWithError:": "@24@0:8^@16", "getMCLLimitWithError:": "C24@0:8^@16",
                "setMCLLimit:error:": "B28@0:8C16^@20"
            ]
            guard methods.allSatisfy({ matches(type, $0.key, $0.value) }) else { return nil }
            return unsafeBitCast(type, to: SmartChargeClient.Type.self).init(clientName: "WattMac")
        #else
            return nil
        #endif
    }

    private static func matches(_ type: AnyClass?, _ selector: String, _ signature: String) -> Bool {
        guard let method = class_getInstanceMethod(type, NSSelectorFromString(selector)),
              let encoding = method_getTypeEncoding(method) else { return false }
        return String(cString: encoding) == signature
    }

    private static func policy(_ client: SmartChargeClient, current: Int) -> ChargePolicy {
        let type: AnyClass? = object_getClass(client)
        guard matches(type, "isMCLCurrentlyEnabled:", "Q24@0:8^@16") else { return .normal }
        var error: NSError?
        let mode = client.isMCLCurrentlyEnabled(&error)
        guard error == nil else { return .normal }
        if mode == 3 { return .temporary }
        if mode == 1, current < 100, matches(type, "temporarilyDisableMCL:", "B24@0:8^@16") {
            return .manual(current)
        }
        var state: UInt = 0
        var limit: UInt = 0
        var allowed = false
        guard mode == 0,
              matches(
                  type, "smartChargingUIState:chargeLimit:chargingOverrideAllowed:withError:", "B48@0:8^Q16^Q24^B32^@40"
              ),
              matches(type, "temporarilyEnableCharging:", "B24@0:8^@16"),
              client.smartChargingUIState(
                  &state, chargeLimit: &limit, chargingOverrideAllowed: &allowed, withError: &error
              ),
              error == nil, allowed else { return .normal }
        return .optimized
    }

    private let client: SmartChargeClient?

    init(version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) {
        client = (version.majorVersion, version.minorVersion) >= (26, 4) ? Self.makeClient() : nil
    }

    func update(to target: Int? = nil) -> State {
        Self.update(client, to: target)
    }

    static func update(_ client: SmartChargeClient?, to target: Int? = nil) -> State {
        guard let client, client.isMCLSupported() else { return .unsupported }
        var error: NSError?
        guard let values = client.availableChargeLimitsWithError(&error), error == nil else { return .unavailable }
        let levels = Set(values.map(\.intValue).filter { (80 ... 100).contains($0) }).sorted()
        guard levels.count > 1 else { return .unsupported }
        var current = Int(client.getMCLLimitWithError(&error))
        guard error == nil, levels.contains(current) else { return .unavailable }
        if let target, target != current {
            guard levels.contains(target), client.setMCLLimit(UInt8(target), error: &error), error == nil
            else { return .unavailable }
            current = Int(client.getMCLLimitWithError(&error))
            guard error == nil, levels.contains(current) else { return .unavailable }
        }
        return .ready(levels: levels, current: current, policy: policy(client, current: current))
    }

    func chargeToFull(_ expected: ChargePolicy) -> Bool {
        Self.chargeToFull(client, expected: expected)
    }

    static func chargeToFull(_ client: SmartChargeClient?, expected: ChargePolicy) -> Bool {
        // Recheck the pause before issuing a one-time override. Never write a permanent 100% limit.
        guard let client, update(client).policy == expected else { return false }
        var error: NSError?
        switch expected {
        case .manual: return client.temporarilyDisableMCL(&error) && error == nil
        case .optimized: return client.temporarilyEnableCharging(&error) && error == nil
        case .normal, .temporary: return false
        }
    }
}
