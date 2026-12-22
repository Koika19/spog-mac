import Foundation

public struct Note: Identifiable, Codable, Equatable {
    public let id: UUID
    public var title: String
    public var body: String
    public var updatedAt: Date

    public init(id: UUID = UUID(), title: String = "", body: String = "", updatedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.body = body
        self.updatedAt = updatedAt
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
}

public enum NoteError: Error, Equatable {
    case empty
    case notFound
}

public struct NotesCollection: Codable, Equatable {
    public private(set) var notes: [Note]

    public init(notes: [Note] = []) {
        self.notes = notes.sorted { $0.updatedAt > $1.updatedAt }
    }

    @discardableResult
    public mutating func addValidated(title: String, body: String, date: Date = Date()) throws -> Note {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
              !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw NoteError.empty
        }
        let note = Note(title: title, body: body, updatedAt: date)
        notes.insert(note, at: 0)
        sort()
        return note
    }

    public mutating func updateValidated(_ note: Note) throws {
        guard let index = notes.firstIndex(where: { $0.id == note.id }) else {
            throw NoteError.notFound
        }
        guard !note.isBlank else { throw NoteError.empty }
        notes[index] = note
        sort()
    }

    @discardableResult
    public mutating func remove(id: UUID) -> Bool {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return false }
        notes.remove(at: index)
        return true
    }

    public func filtered(query: String) -> [Note] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return notes }
        return notes.filter {
            $0.title.localizedCaseInsensitiveContains(needle) ||
            $0.body.localizedCaseInsensitiveContains(needle)
        }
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
        notes.sort { $0.updatedAt > $1.updatedAt }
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
