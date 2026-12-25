import AppKit
import Darwin

actor SignificantEnergyReader {
    static let shared = SignificantEnergyReader()

    private typealias Query = @convention(c) (UInt64, Int32, Double) -> Unmanaged<NSDictionary>?
    private let query: Query? = {
        guard let library = dlopen("/usr/lib/libsystemstats.dylib", RTLD_LOCAL | RTLD_NOW),
              let address = dlsym(library, "systemstats_get_top_coalitions")
        else { return nil }
        return unsafeBitCast(address, to: Query.self)
    }()

    func read() -> [SignificantEnergyApp]? {
        guard let query, !Task.isCancelled else { return nil }
        return autoreleasepool {
            // Control Center: up to five coalitions averaging 500 impact units/s over two minutes.
            let report = query(120, 5, 60_000)?.takeUnretainedValue()
            return SignificantEnergyApp.parse(report) { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }
        }
    }
}
