import Foundation

extension Bundle {
    static let wattMac: Bundle = Bundle.main.bundleURL.pathExtension == "app" ? .main : .module
}
