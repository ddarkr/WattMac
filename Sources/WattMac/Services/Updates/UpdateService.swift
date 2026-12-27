import CryptoKit
import Foundation

struct UpdateRelease: Sendable, Equatable {
    let version: String
    let notes: String
    let archiveURL: URL
    let signatureURL: URL
}

enum UpdateService {
    private struct Asset: Decodable {
        let name: String
        let browserDownloadUrl: String
    }

    private struct Release: Decodable {
        let tagName: String
        let body: String?
        let draft: Bool
        let prerelease: Bool
        let assets: [Asset]
    }

    private static let session = URLSession(configuration: .ephemeral, delegate: Redirects(), delegateQueue: nil)

    static func latest(currentVersion: String) async throws -> UpdateRelease? {
        guard let url = URL(string: "https://api.github.com/repos/ddarkr/WattMac/releases/latest") else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue("WattMac", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        try check(response)
        return try parse(data, currentVersion: currentVersion)
    }

    static func parse(_ data: Data, currentVersion: String) throws -> UpdateRelease? {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let release = try decoder.decode(Release.self, from: data)
        guard !release.draft, !release.prerelease else { return nil }
        guard release.tagName.hasPrefix("v") else { throw URLError(.cannotParseResponse) }
        let version = String(release.tagName.dropFirst())
        guard try components(currentVersion).lexicographicallyPrecedes(components(version)) else { return nil }

        let archive = try archiveURL(version: version)
        let signature = archive.appendingPathExtension("sig")
        for url in [archive, signature] {
            guard release.assets.contains(where: {
                $0.name == url.lastPathComponent && $0.browserDownloadUrl == url.absoluteString
            }) else { throw URLError(.badURL) }
        }
        return UpdateRelease(version: version, notes: release.body ?? "", archiveURL: archive, signatureURL: signature)
    }

    private static func components(_ version: String) throws -> [UInt] {
        guard version.wholeMatch(of: /[0-9]+(?:\.[0-9]+)+/) != nil else { throw URLError(.cannotParseResponse) }
        var parts = try version.split(separator: ".").map { part in
            guard let value = UInt(part) else { throw URLError(.cannotParseResponse) }
            return value
        }
        while parts.last == 0 { parts.removeLast() }
        return parts
    }

    private static func archiveURL(version: String) throws -> URL {
        let base = "https://github.com/ddarkr/WattMac/releases/download/v\(version)"
        guard let url = URL(string: "\(base)/WattMac-\(version)-arm64.zip") else { throw URLError(.badURL) }
        return url
    }

    static func download(_ release: UpdateRelease, publicKey: String) async throws -> URL {
        try await download(release, publicKey: publicKey) { try await session.download(from: $0) }
    }

    static func download(
        _ release: UpdateRelease,
        publicKey: String,
        fetch: @Sendable (URL) async throws -> (URL, URLResponse)
    ) async throws -> URL {
        _ = try components(release.version)
        let archive = try archiveURL(version: release.version)
        guard release.archiveURL == archive, release.signatureURL == archive.appendingPathExtension("sig") else {
            throw URLError(.badURL)
        }
        guard let rawKey = Data(base64Encoded: publicKey), rawKey.count == 32 else {
            throw URLError(.cannotDecodeContentData)
        }
        let key = try Curve25519.Signing.PublicKey(rawRepresentation: rawKey)
        let (file, response) = try await fetch(release.signatureURL)
        defer { try? FileManager.default.removeItem(at: file) }
        try check(response)
        let text = try String(contentsOf: file, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let signature = Data(base64Encoded: text), signature.count == 64 else {
            throw URLError(.cannotDecodeContentData)
        }

        let (zip, downloadResponse) = try await fetch(archive)
        do {
            try check(downloadResponse)
            let bytes = try Data(contentsOf: zip, options: .mappedIfSafe)
            guard key.isValidSignature(signature, for: bytes) else { throw URLError(.cannotDecodeContentData) }
            return zip
        } catch {
            try? FileManager.default.removeItem(at: zip)
            throw error
        }
    }

    private static func check(_ response: URLResponse) throws {
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
    }

    private final class Redirects: NSObject, URLSessionTaskDelegate {
        func urlSession(
            _: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection _: HTTPURLResponse,
            newRequest request: URLRequest
        ) async -> URLRequest? {
            guard task.originalRequest?.url?.host == "github.com",
                  let url = request.url, url.scheme == "https", url.port == nil,
                  url.user == nil, url.password == nil,
                  url.host == "release-assets.githubusercontent.com" || url.host == "objects.githubusercontent.com"
            else { return nil }
            return request
        }
    }
}
