import Foundation
import Security

enum UpdateInstaller {
    private enum Failure: Error {
        case unsafeLocation, invalidArchive, invalidBundle, invalidSignature
    }

    private struct Metadata {
        let build: UInt
        let version: String
        let key: Data
    }

    // The caller verifies the detached signature before handing off the ZIP on a background task.
    static func prepare(archive: URL, release: UpdateRelease, currentApp: URL) throws -> URL {
        let files = FileManager.default
        let parent = currentApp.deletingLastPathComponent()
        guard currentApp.isFileURL, currentApp.pathExtension == "app",
              !currentApp.pathComponents.contains("AppTranslocation"),
              !currentApp.pathComponents.contains(".Trash"),
              !currentApp.pathComponents.contains(".Trashes"),
              files.isDeletableFile(atPath: currentApp.path),
              files.isWritableFile(atPath: parent.path),
              try archive.resourceValues(forKeys: [.fileResourceTypeKey]).fileResourceType == .regular
        else { throw Failure.unsafeLocation }
        let installed = try metadata(of: currentApp)
        let staging = parent.appendingPathComponent(".WattMac-update-\(UUID().uuidString)", isDirectory: true)
        try files.createDirectory(
            at: staging,
            withIntermediateDirectories: false,
            attributes: [.posixPermissions: 0o700]
        )
        do {
            try extract(archive, to: staging)
            let app = staging.appendingPathComponent("WattMac.app", isDirectory: true)
            let candidate = try metadata(of: app)
            guard candidate.build > installed.build, candidate.version == release.version,
                  candidate.key == installed.key else { throw Failure.invalidBundle }
            try validateSignature(of: app)
            return app
        } catch {
            try? files.removeItem(at: staging)
            throw error
        }
    }

    private static func extract(_ archive: URL, to staging: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-x", "-k", archive.path, staging.path]
        try process.run()
        process.waitUntilExit()
        let files = FileManager.default
        guard process.terminationReason == .exit, process.terminationStatus == 0,
              try files.attributesOfItem(atPath: staging.path)[.posixPermissions] as? Int == 0o700,
              try files.contentsOfDirectory(atPath: staging.path) == ["WattMac.app"]
        else { throw Failure.invalidArchive }

        try validateContents(of: staging)
    }

    private static func validateContents(of directory: URL) throws {
        let entries = try FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.fileResourceTypeKey]
        )
        for entry in entries {
            switch try entry.resourceValues(forKeys: [.fileResourceTypeKey]).fileResourceType {
            case .directory: try validateContents(of: entry)
            case .regular: continue
            default: throw Failure.invalidArchive
            }
        }
    }

    private static func metadata(of app: URL) throws -> Metadata {
        let plist = app.appendingPathComponent("Contents/Info.plist")
        // O_NOFOLLOW_ANY also rejects substitutions of the bundle or any enclosing directory.
        let descriptor = open(plist.path, O_RDONLY | O_NOFOLLOW_ANY | O_CLOEXEC | O_NONBLOCK)
        guard descriptor >= 0 else { throw Failure.unsafeLocation }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        guard let data = try handle.readToEnd(),
              let info = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              info["CFBundleIdentifier"] as? String == "app.doda.PowerMonitor",
              info["CFBundleExecutable"] as? String == "WattMac",
              info["CFBundlePackageType"] as? String == "APPL",
              let version = info["CFBundleShortVersionString"] as? String,
              let number = info["CFBundleVersion"] as? String, let build = UInt(number),
              let encoded = info["WattMacUpdatePublicKey"] as? String,
              let key = Data(base64Encoded: encoded), key.count == 32,
              let minimum = info["LSMinimumSystemVersion"] as? String, supports(minimum)
        else { throw Failure.invalidBundle }
        return Metadata(build: build, version: version, key: key)
    }

    private static func supports(_ minimum: String) -> Bool {
        let parts = minimum.split(separator: ".", omittingEmptySubsequences: false)
        guard (1 ... 3).contains(parts.count), parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy(\.isNumber) })
        else { return false }
        let numbers = parts.compactMap { Int($0) }
        guard numbers.count == parts.count else { return false }
        let version = OperatingSystemVersion(majorVersion: numbers[0], minorVersion: numbers.count > 1 ? numbers[1] : 0,
                                             patchVersion: numbers.count > 2 ? numbers[2] : 0)
        return ProcessInfo.processInfo.isOperatingSystemAtLeast(version)
    }

    private static func validateSignature(of app: URL) throws {
        let binary = app.appendingPathComponent("Contents/MacOS/WattMac")
        let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures | kSecCSCheckNestedCode)
        var code: SecStaticCode?
        var info: CFDictionary?
        guard FileManager.default.isExecutableFile(atPath: binary.path),
              let architectures = CFBundleCopyExecutableArchitecturesForURL(binary as CFURL) as? [Int],
              architectures.contains(Int(kCFBundleExecutableArchitectureARM64)),
              SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess,
              SecCodeCopySigningInformation(code, [], &info) == errSecSuccess,
              let fields = info as? [String: Any],
              fields[kSecCodeInfoIdentifier as String] as? String == "app.doda.PowerMonitor",
              let bits = fields[kSecCodeInfoFlags as String] as? UInt32,
              SecCodeSignatureFlags(rawValue: bits).contains(.runtime) else { throw Failure.invalidSignature }
    }
}
