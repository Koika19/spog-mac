import Foundation

/// A single work item (project, task, or event) that is not part of the semester plan.
public struct WorkItem: Identifiable, Codable, Equatable {
    public let id: UUID
    public var name: String
    public var deadline: Date?
    public var comments: [WorkComment]

    public init(
        id: UUID = UUID(),
        name: String,
        deadline: Date? = nil
    ) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.deadline = deadline
        self.comments = []
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, deadline, comments
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.deadline = try container.decodeIfPresent(Date.self, forKey: .deadline)
        let comments = try container.decodeIfPresent([WorkComment].self, forKey: .comments) ?? []
        self.comments = comments
    }
}

/// A comment attached to a work item.
public struct WorkComment: Identifiable, Codable, Equatable {
    public let id: UUID
    public var text: String
    public var createdAt: Date

    public init(id: UUID = UUID(), text: String, createdAt: Date = Date()) {
        self.id = id
        self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, text, createdAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.text = try container.decode(String.self, forKey: .text)
        self.createdAt = try container.decode(Date.self, forKey: .createdAt)
    }
}

public struct WorkLibrary: Codable, Equatable {
    public private(set) var items: [WorkItem]

    public init(items: [WorkItem] = []) {
        self.items = items
    }

    @discardableResult
    public mutating func addItem(
        name: String,
        deadline: Date? = nil
    ) -> WorkItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let item = WorkItem(name: trimmed, deadline: deadline)
        items.append(item)
        return item
    }

    public mutating func removeItem(id: UUID) {
        items.removeAll { $0.id == id }
    }

    public mutating func addComment(itemID: UUID, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard let index = items.firstIndex(where: { $0.id == itemID }) else { return }
        items[index].comments.append(WorkComment(text: trimmed))
    }

    public mutating func removeComment(itemID: UUID, commentID: UUID) {
        guard let index = items.firstIndex(where: { $0.id == itemID }) else { return }
        items[index].comments.removeAll { $0.id == commentID }
    }

    public func items(matching query: String) -> [WorkItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return items }
        return items.filter { $0.name.localizedCaseInsensitiveContains(trimmed) }
    }
}

public enum WorkStore {
    public static func load(from url: URL) -> WorkLibrary {
        guard let data = try? Data(contentsOf: url) else {
            return WorkLibrary()
        }
        return (try? JSONDecoder().decode(WorkLibrary.self, from: data)) ?? WorkLibrary()
    }

    public static func save(_ library: WorkLibrary, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(library)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
