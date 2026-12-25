import Foundation

struct SignificantEnergyApp: Identifiable, Sendable {
    let id: String
    let name: String
    let url: URL

    static func parse(_ report: NSDictionary?, locate: (String) -> URL?) -> [Self]? {
        guard let ids = report?["bundle_identifiers"] as? [String],
              let owners = report?["responsible_bundle_identifiers"] as? [String],
              let names = report?["display_names"] as? [String],
              owners.count == ids.count, names.count == ids.count
        else { return nil }

        var apps: [Self] = []
        for index in ids.indices {
            // Preserve systemstats' ranking when helpers share a responsible app.
            for id in [owners[index], ids[index]] where !id.isEmpty {
                guard !id.contains(";"), !id.contains(":"),
                      let url = locate(id), url.pathExtension == "app"
                else { continue }
                if apps.contains(where: { $0.id == id }) { break }
                let displayName = names[index].isEmpty
                    ? FileManager.default.displayName(atPath: url.path) : names[index]
                let name = displayName.hasSuffix(".app") ? String(displayName.dropLast(4)) : displayName
                apps.append(Self(id: id, name: name, url: url))
                break
            }
        }
        return apps
    }
}
