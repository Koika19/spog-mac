import XCTest

@testable import SpogMacCore

final class NotesTests: XCTestCase {
    func testPinnedNotesSortAboveRecentOnes() {
        var notes = NotesCollection()
        let older = Note(title: "Old", body: "a", updatedAt: Date(timeIntervalSince1970: 100), isPinned: true)
        let newer = Note(title: "New", body: "b", updatedAt: Date(timeIntervalSince1970: 200))
        notes = NotesCollection(notes: [newer, older])
        XCTAssertEqual(notes.notes.map(\.id), [older.id, newer.id])

        var collection = NotesCollection()
        let first = Note(title: "First", body: "x", updatedAt: Date(timeIntervalSince1970: 10))
        let second = Note(title: "Second", body: "y", updatedAt: Date(timeIntervalSince1970: 20))
        collection = NotesCollection(notes: [second, first])
        XCTAssertTrue(collection.setPinned(id: first.id, pinned: true))
        XCTAssertEqual(collection.notes.first?.id, first.id)
        XCTAssertTrue(collection.setPinned(id: first.id, pinned: false))
        XCTAssertEqual(collection.notes.first?.id, second.id)
    }

    func testTagsAreNormalizedAndFilterable() throws {
        var notes = NotesCollection()
        var note = try notes.addValidated(title: "Lecture", body: "Derivatives", date: Date(timeIntervalSince1970: 100))
        note.tags = Note.normalizedTags([" math ", "MATH", "", "exam", "exam", "very long tag name that is clipped"])
        try notes.updateValidated(note)
        XCTAssertEqual(notes.notes.first?.tags.count, 3)
        XCTAssertEqual(notes.notes.first?.tags[0], "math")
        XCTAssertEqual(notes.filtered(query: "", tag: "MATH").count, 1)
        XCTAssertEqual(notes.filtered(query: "deriv", tag: "math").count, 1)
        XCTAssertEqual(notes.filtered(query: "", tag: "physics").count, 0)
        XCTAssertEqual(notes.filtered(query: "math").count, 1)
        XCTAssertEqual(notes.allTags, ["exam", "math", "very long tag name that"])
    }

    func testDuplicateCreatesUnpinnedCopyWithNewID() throws {
        var notes = NotesCollection()
        let original = try notes.addValidated(title: "Plan", body: "Steps", date: Date(timeIntervalSince1970: 100))
        _ = notes.setPinned(id: original.id, pinned: true)
        let copy = try XCTUnwrap(notes.duplicate(id: original.id, date: Date(timeIntervalSince1970: 200)))
        XCTAssertNotEqual(copy.id, original.id)
        XCTAssertEqual(copy.title, "Plan")
        XCTAssertEqual(copy.body, "Steps")
        XCTAssertFalse(copy.isPinned)
        XCTAssertEqual(notes.notes.count, 2)
        XCTAssertEqual(notes.notes.first?.id, original.id)
    }

    func testDecodesOlderNotesWithoutPinOrTags() throws {
        let json = """
        {"notes":[{"id":"11111111-1111-1111-1111-111111111111","title":"Legacy","body":"Text","updatedAt":"2026-01-01T10:00:00Z"}]}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(NotesCollection.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.notes.count, 1)
        XCTAssertFalse(decoded.notes[0].isPinned)
        XCTAssertTrue(decoded.notes[0].tags.isEmpty)
        XCTAssertEqual(decoded.notes[0].wordCount, 1)
    }

    func testQuickNotesFlagDecodeAndFilter() throws {
        var collection = NotesCollection()
        try collection.addValidated(title: "Обычная", body: "Текст", date: Date(timeIntervalSince1970: 100))
        let quick = try collection.addValidated(title: "", body: "Купить билеты", date: Date(timeIntervalSince1970: 200), isQuick: true)
        try collection.addValidated(title: "", body: "Позвонить", date: Date(timeIntervalSince1970: 300), isQuick: true)
        XCTAssertEqual(collection.quickNotes.map(\.body), ["Позвонить", "Купить билеты"])
        XCTAssertEqual(collection.quickNotes.first?.id, collection.notes.first(where: { $0.body == "Позвонить" })?.id)
        XCTAssertTrue(quick.isQuick)
        XCTAssertEqual(collection.duplicate(id: quick.id, date: Date(timeIntervalSince1970: 400))?.isQuick, true)

        let data = try JSONEncoder().encode(collection)
        let decoded = try JSONDecoder().decode(NotesCollection.self, from: data)
        XCTAssertEqual(decoded.quickNotes.count, 3)

        // Old notes without the flag still decode as regular notes.
        let legacy = """
        {"notes":[{"id":"11111111-1111-1111-1111-111111111111","title":"Старая","body":"Текст","updatedAt":"2026-01-01T10:00:00Z","isPinned":false,"tags":[]}]}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let legacyCollection = try decoder.decode(NotesCollection.self, from: Data(legacy.utf8))
        XCTAssertEqual(legacyCollection.notes.count, 1)
        XCTAssertFalse(legacyCollection.notes[0].isQuick)
        XCTAssertTrue(legacyCollection.quickNotes.isEmpty)
    }
}
