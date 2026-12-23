import Foundation

public struct Note: Identifiable, Codable, Equatable {
    public let id: UUID
    public var title: String
    public var body: String
    public var updatedAt: Date
    public var isPinned: Bool
    public var tags: [String]
    /// True for notes captured through a quick-note field.
    public var isQuick: Bool

    public init(
        id: UUID = UUID(),
        title: String = "",
        body: String = "",
        updatedAt: Date = Date(),
        isPinned: Bool = false,
        tags: [String] = [],
        isQuick: Bool = false
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.updatedAt = updatedAt
        self.isPinned = isPinned
        self.tags = Note.normalizedTags(tags)
        self.isQuick = isQuick
    }

    /// Trimmed title, falling back to the first non-empty body line.
    public var effectiveTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        let firstLine = body
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty }
        return firstLine ?? ""
    }

    public var isBlank: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var wordCount: Int {
        body.split(whereSeparator: \.isWhitespace).count
    }

    /// Trims, deduplicates case-insensitively, and keeps tag chips compact.
    public static func normalizedTags(_ raw: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for value in raw {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let clipped = String(trimmed.prefix(24))
            let key = clipped.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            result.append(clipped)
            if result.count >= 8 { break }
        }
        return result
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, body, updatedAt, isPinned, tags, isQuick
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        self.body = try container.decodeIfPresent(String.self, forKey: .body) ?? ""
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
        self.isPinned = try container.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        self.tags = Note.normalizedTags(try container.decodeIfPresent([String].self, forKey: .tags) ?? [])
        self.isQuick = try container.decodeIfPresent(Bool.self, forKey: .isQuick) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(body, forKey: .body)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(isPinned, forKey: .isPinned)
        try container.encode(tags, forKey: .tags)
        try container.encode(isQuick, forKey: .isQuick)
    }
}

public enum NoteError: Error, Equatable {
    case empty
    case notFound
}

public struct NotesCollection: Codable, Equatable {
    public private(set) var notes: [Note]

    public init(notes: [Note] = []) {
        self.notes = notes
        sort()
    }

    private enum CodingKeys: String, CodingKey {
        case notes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decoded = try container.decodeIfPresent([Note].self, forKey: .notes) ?? []
        self.init(notes: decoded)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(notes, forKey: .notes)
    }

    @discardableResult
    public mutating func addValidated(title: String, body: String, date: Date = Date(), isQuick: Bool = false) throws -> Note {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
              !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw NoteError.empty
        }
        let note = Note(title: title, body: body, updatedAt: date, isQuick: isQuick)
        notes.insert(note, at: 0)
        sort()
        return note
    }

    public mutating func updateValidated(_ note: Note) throws {
        guard let index = notes.firstIndex(where: { $0.id == note.id }) else {
            throw NoteError.notFound
        }
        guard !note.isBlank else { throw NoteError.empty }
        var sanitized = note
        sanitized.tags = Note.normalizedTags(note.tags)
        notes[index] = sanitized
        sort()
    }

    @discardableResult
    public mutating func remove(id: UUID) -> Bool {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return false }
        notes.remove(at: index)
        return true
    }

    /// Pins or unpins a note. Pinned notes stay on top without changing edit time.
    @discardableResult
    public mutating func setPinned(id: UUID, pinned: Bool) -> Bool {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return false }
        notes[index].isPinned = pinned
        sort()
        return true
    }

    /// Creates a copy with a new id. The copy is never pinned.
    @discardableResult
    public mutating func duplicate(id: UUID, date: Date = Date()) -> Note? {
        guard let existing = notes.first(where: { $0.id == id }) else { return nil }
        let copy = Note(
            title: existing.title,
            body: existing.body,
            updatedAt: date,
            isPinned: false,
            tags: existing.tags,
            isQuick: existing.isQuick
        )
        notes.insert(copy, at: 0)
        sort()
        return copy
    }

    public func filtered(query: String, tag: String? = nil) -> [Note] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let activeTag = tag?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return notes.filter { note in
            if let activeTag, !activeTag.isEmpty {
                guard note.tags.contains(where: { $0.lowercased() == activeTag }) else { return false }
            }
            guard !needle.isEmpty else { return true }
            return note.title.localizedCaseInsensitiveContains(needle) ||
                note.body.localizedCaseInsensitiveContains(needle) ||
                note.tags.contains(where: { $0.localizedCaseInsensitiveContains(needle) })
        }
    }

    /// Quick notes, newest first, for the home dashboard and menu bar.
    public var quickNotes: [Note] {
        notes
            .filter { $0.isQuick }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    /// Every tag in the collection, sorted for the filter bar.
    public var allTags: [String] {
        var byKey: [String: String] = [:]
        for note in notes {
            for tag in note.tags {
                let key = tag.lowercased()
                if byKey[key] == nil { byKey[key] = tag }
            }
        }
        return byKey.values.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    /// Union with another collection; for equal ids the newer `updatedAt` wins.
    public func merged(with other: NotesCollection) -> NotesCollection {
        var byID: [UUID: Note] = [:]
        for note in notes { byID[note.id] = note }
        for note in other.notes {
            if let existing = byID[note.id] {
                if note.updatedAt > existing.updatedAt { byID[note.id] = note }
            } else {
                byID[note.id] = note
            }
        }
        return NotesCollection(notes: Array(byID.values))
    }

    private mutating func sort() {
        notes.sort { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt > rhs.updatedAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }
}

public enum NotesStore {
    public static func load(from url: URL) -> NotesCollection {
        guard let data = try? Data(contentsOf: url) else {
            return NotesCollection()
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(NotesCollection.self, from: data)) ?? NotesCollection()
    }

    public static func save(_ notes: NotesCollection, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(notes)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
