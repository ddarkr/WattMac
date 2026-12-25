import CoreGraphics
import IOKit

final class SMC {
    private struct KeyInfo {
        let size: UInt32
        let type: UInt32
    }

    private var connection: io_connect_t = 0
    private var keys: [UInt32: KeyInfo] = [:]
    private var missing: Set<UInt32> = []

    deinit { reset() }

    func reset() {
        if connection != 0 { IOServiceClose(connection) }
        connection = 0
        keys.removeAll(keepingCapacity: true)
        missing.removeAll(keepingCapacity: true)
    }

    func sample() -> Reading {
        if connection == 0 {
            let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
            guard service != 0 else { return Reading() }
            defer { IOObjectRelease(service) }
            guard IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS else { return Reading() }
        }

        var result = Reading()
        result.system = value("PSTR", in: 0.01 ... 400)
        result.input = value("PDTR", in: 0 ... 300)
        #if arch(arm64)
            if let current = value("B0AC", in: -30 ... 30), let voltage = value("B0AV", in: 5 ... 25) {
                result.battery = current * voltage
            }
        #endif
        if Self.internalDisplayActive {
            result.display = value("PBwo", in: 0.05 ... 80) ?? value("PDBR", in: 0.05 ... 80)
        }
        var output: Double?
        for port in 1 ... 4 {
            guard let volts = value("D\(port)JV", in: 4 ... 50), let amps = value("D\(port)JI", in: 0 ... 5) else {
                continue
            }
            output = (output ?? 0) + volts * amps
        }
        result.usb = output
        return result
    }

    private static var internalDisplayActive: Bool {
        withUnsafeTemporaryAllocation(of: CGDirectDisplayID.self, capacity: 16) { displays in
            var count: UInt32 = 0
            guard CGGetActiveDisplayList(UInt32(displays.count), displays.baseAddress, &count) == .success else {
                return false
            }
            return displays.prefix(Int(count)).contains {
                CGDisplayIsBuiltin($0) != 0 && CGDisplayIsAsleep($0) == 0
            }
        }
    }

    private func value(_ name: String, in range: ClosedRange<Double>) -> Double? {
        let key = name.utf8.reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        guard connection != 0, !missing.contains(key) else { return nil }
        if keys[key] == nil { _ = request(key, info: nil) }
        guard let info = keys[key], let bits = request(key, info: info),
              let result = Self.decode(
                  type: info.type, size: info.size, bits: bits, battery: name == "B0AC" || name == "B0AV"
              ),
              range.contains(result)
        else { return nil }
        return result
    }

    // AppleSMC selector 2 takes an 80-byte SMCKeyData struct in each direction.
    // Keep offsets explicit: Swift structs don't guarantee the C ABI's padding.
    private func request(_ key: UInt32, info: KeyInfo?) -> UInt32? {
        withUnsafeTemporaryAllocation(byteCount: 160, alignment: 4) { storage in
            guard let input = storage.baseAddress else { return nil }
            let output = input.advanced(by: 80)
            input.initializeMemory(as: UInt8.self, repeating: 0, count: 80)
            input.storeBytes(of: key, as: UInt32.self)
            input.storeBytes(of: info?.size ?? 0, toByteOffset: 28, as: UInt32.self)
            input.storeBytes(of: info == nil ? 9 : 5, toByteOffset: 42, as: UInt8.self) // read info / read bytes
            var count = 80
            let status = IOConnectCallStructMethod(connection, 2, input, 80, output, &count)
            if status == kIOReturnNotOpen || status == kIOReturnNoDevice { reset() }
            guard status == KERN_SUCCESS, count == 80 else { return nil }
            let result = output.load(fromByteOffset: 40, as: UInt8.self)
            if result == 0x84 { missing.insert(key) } // key not found
            guard result == 0 else { return nil }
            if info != nil { return output.load(fromByteOffset: 48, as: UInt32.self) }
            let size = output.load(fromByteOffset: 28, as: UInt32.self)
            guard size == 2 || size == 4 else { return nil }
            keys[key] = KeyInfo(size: size, type: output.load(fromByteOffset: 32, as: UInt32.self))
            return nil
        }
    }

    static func decode(type: UInt32, size: UInt32, bits: UInt32, battery: Bool) -> Double? {
        let word = UInt16(truncatingIfNeeded: bits)
        switch (type, size) {
        case (0x666C_7420, 4): // flt
            let number = Float(bitPattern: bits)
            return number.isFinite ? Double(number) : nil
        case (0x7369_3136, 2) where battery: // si16, mA
            return Double(Int16(bitPattern: word)) / 1_000
        case (0x7569_3136, 2) where battery: // ui16, mV
            return Double(word) / 1_000
        case (0x6670_6532, 2): // fpe2
            return Double(word.bigEndian) / 4
        case (0x7370_3738, 2): // sp78
            return Double(Int16(bitPattern: word.bigEndian)) / 256
        default: return nil
        }
    }
}
