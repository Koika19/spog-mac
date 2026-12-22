import XCTest
@testable import SpogMacCore

final class BackupNotesTests: XCTestCase {
    func testVersion1BackupWithoutNotesDecodes() throws {
        let json = """
        {"version":1,"exportedAt":"2026-12-22T10:00:00Z","planner":{"semesterName":"Осень 2026","courses":[],"tasks":[]},"schedule":{"meetings":[]}}
        """
        let backup = try SpogBackupStore.backup(from: Data(json.utf8))
        XCTAssertEqual(backup.version, 1)
        XCTAssertEqual(backup.planner.semesterName, "Осень 2026")
        XCTAssertTrue(backup.schedule.meetings.isEmpty)
        XCTAssertTrue(backup.notes.notes.isEmpty)
    }

    func testVersion2RoundTripPreservesNotes() throws {
        var notes = NotesCollection()
        _ = try notes.addValidated(title: "Идея", body: "Сделать планер", date: Date(timeIntervalSince1970: 1_800_000_000))
        let backup = SpogBackup(
            exportedAt: Date(timeIntervalSince1970: 1_799_000_000),
            planner: SemesterPlanner(semesterName: "Осень 2026"),
            notes: notes
        )
        let data = try SpogBackupStore.data(for: backup)
        let restored = try SpogBackupStore.backup(from: data)
        XCTAssertEqual(restored.version, 2)
        XCTAssertEqual(restored.notes.notes.first?.title, "Идея")
    }

    func testNotesMergeKeepsNewerPerIDAndUnions() {
        let sharedID = UUID()
        let older = Note(id: sharedID, title: "Старая", body: "1", updatedAt: Date(timeIntervalSince1970: 100))
        let newer = Note(id: sharedID, title: "Новая", body: "2", updatedAt: Date(timeIntervalSince1970: 200))
        let onlyLocal = Note(title: "Локальная", body: "x", updatedAt: Date(timeIntervalSince1970: 300))
        let onlyRemote = Note(title: "Из копии", body: "y", updatedAt: Date(timeIntervalSince1970: 400))
        let local = NotesCollection(notes: [older, onlyLocal])
        let remote = NotesCollection(notes: [newer, onlyRemote])
        let merged = local.merged(with: remote)
        XCTAssertEqual(merged.notes.count, 3)
        XCTAssertEqual(merged.notes.first(where: { $0.id == sharedID })?.title, "Новая")
    }
}
