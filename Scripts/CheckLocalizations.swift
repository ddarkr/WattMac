import Foundation

struct Catalog: Decodable {
    struct Entry: Decodable {}
    let strings: [String: Entry]
}

struct StringsData: Decodable {
    struct Location: Decodable {
        let startingLine: Int
    }

    struct Entry: Decodable {
        let key: String
        let location: Location
    }

    let source: String
    let tables: [String: [Entry]]
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(1)
}

func load<Value: Decodable>(_ type: Value.Type, from file: URL) -> Value {
    do {
        return try JSONDecoder().decode(type, from: Data(contentsOf: file))
    } catch {
        fail("\(file.path): error: \(error)")
    }
}

guard CommandLine.arguments.count == 2,
      let files = FileManager.default.enumerator(atPath: CommandLine.arguments[1]) else {
    fail("Usage: swift Scripts/CheckLocalizations.swift <stringsdata directory>")
}

let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let catalogPath = "Resources/Localizable.xcstrings"
let catalog = load(Catalog.self, from: URL(fileURLWithPath: catalogPath))
// xcstringstool extracts interpolation without Swift type information.
let keys = Set(catalog.strings.keys.map {
    $0.replacingOccurrences(of: "%@", with: "%arg").replacingOccurrences(of: "%lld", with: "%arg")
})
var foundKeys = false
var errors: [String] = []

for case let path as String in files where path.hasSuffix(".stringsdata") {
    let data = load(StringsData.self, from: directory.appendingPathComponent(path))
    for entry in data.tables["Localizable"] ?? [] {
        foundKeys = true
        if !keys.contains(entry.key) {
            let location = "\(data.source):\(entry.location.startingLine)"
            errors.append("\(location): error: missing ‘\(entry.key)’ in \(catalogPath)")
        }
    }
    for entry in data.tables["__PotentialKeys"] ?? []
        where entry.key.range(of: #"\p{Hangul}"#, options: .regularExpression) != nil {
        errors.append("\(data.source):\(entry.location.startingLine): error: localize ‘\(entry.key)’")
    }
}

if !errors.isEmpty {
    fail(errors.sorted().joined(separator: "\n"))
}
guard foundKeys else {
    fail("error: No Localizable keys in \(directory.path). Check xcstringstool extraction.")
}
