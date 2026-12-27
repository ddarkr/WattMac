import Foundation

struct ReleaseNotes: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case heading
        case paragraph
        case bullet
        case number(Int)
    }

    struct Block: Equatable, Sendable {
        let kind: Kind
        let text: AttributedString
    }

    let blocks: [Block]

    var preview: ArraySlice<Block> {
        let headingCount = blocks.first?.kind == .heading ? 1 : 0
        let body = blocks.dropFirst(headingCount).prefix(3).prefix { $0.kind != .heading }
        return blocks.prefix(headingCount + body.count)
    }

    init(_ markdown: String) {
        let source = markdown.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty else {
            blocks = []
            return
        }

        do {
            blocks = try Self.parse(AttributedString(markdown: source))
        } catch {
            blocks = [Block(kind: .paragraph, text: AttributedString(source))]
        }
    }

    private static func parse(_ document: AttributedString) -> [Block] {
        document.runs[\.presentationIntent].compactMap { intent, range in
            guard intent?.components.first?.kind != .thematicBreak else { return nil }
            var text = AttributedString(document[range])
            guard text.characters.contains(where: { !$0.isWhitespace }) else { return nil }
            text.presentationIntent = nil
            text.link = nil
            text.imageURL = nil
            return Block(kind: kind(for: intent), text: text)
        }
    }

    private static func kind(for intent: PresentationIntent?) -> Kind {
        guard let intent else { return .paragraph }
        var ordinal: Int?
        for component in intent.components {
            switch component.kind {
            case .header: return .heading
            case .listItem(let number): ordinal = number
            case .unorderedList: return .bullet
            case .orderedList: return .number(ordinal ?? 1)
            default: continue
            }
        }
        return .paragraph
    }
}
