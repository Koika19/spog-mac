import Foundation

public struct ClipboardCollection: Codable, Equatable {
    public static let maximumEntries = 100

    public private(set) var entries: [ClipboardItem]

    public init(entries: [ClipboardItem] = []) {
        var ids: Set<UUID> = []
        self.entries = []
        for item in entries {
            if self.entries.count == Self.maximumEntries { break }
            guard ClipboardItem.canStore(item.text), ids.insert(item.id).inserted else { continue }
            self.entries.append(item)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case entries
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(entries: try container.decode([ClipboardItem].self, forKey: .entries))
    }

    @discardableResult
    public mutating func append(_ item: ClipboardItem) -> Bool {
        guard entries.count < Self.maximumEntries, ClipboardItem.canStore(item.text),
            !entries.contains(where: { $0.id == item.id })
        else { return false }
        entries.append(item)
        return true
    }

    @discardableResult
    public mutating func remove(id: UUID) -> Bool {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return false }
        entries.remove(at: index)
        return true
    }

    public mutating func clear() {
        entries.removeAll()
    }

    public var isEmpty: Bool { entries.isEmpty }
    public var combinedText: String { entries.map(\.text).joined(separator: "\n") }
}

public enum ClipboardCollectionStore {
    public static func load(from url: URL) -> ClipboardCollection {
        (try? ClipboardJSON.decode(ClipboardCollection.self, from: ClipboardJSON.read(from: url)))
            ?? ClipboardCollection()
    }

    public static func save(_ collection: ClipboardCollection, to url: URL) throws {
        try ClipboardJSON.write(ClipboardJSON.encode(collection), to: url)
    }
}
