import Foundation

@objc protocol SmartChargeClient {
    init?(clientName: NSString)
    func isMCLSupported() -> Bool
    func availableChargeLimitsWithError(_ error: NSErrorPointer) -> [NSNumber]?
    func getMCLLimitWithError(_ error: NSErrorPointer) -> UInt8
    func setMCLLimit(_ limit: UInt8, error: NSErrorPointer) -> Bool
    func isMCLCurrentlyEnabled(_ error: NSErrorPointer) -> UInt
    func smartChargingUIState(
        _ state: UnsafeMutablePointer<UInt>, chargeLimit: UnsafeMutablePointer<UInt>,
        chargingOverrideAllowed: UnsafeMutablePointer<Bool>, withError: NSErrorPointer
    ) -> Bool
    func temporarilyDisableMCL(_ error: NSErrorPointer) -> Bool
    func temporarilyEnableCharging(_ error: NSErrorPointer) -> Bool
}
