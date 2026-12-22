import XCTest
@testable import SpogMacCore

final class ModulesTests: XCTestCase {
    // MARK: - Settings

    func testSettingsDefaultsEnableAllModulesAndClampValues() {
        let defaults = AppSettings()
        XCTAssertEqual(defaults.enabledModules, AppModule.allCases)
        XCTAssertTrue(defaults.isEnabled(.planner))
        XCTAssertTrue(defaults.isEnabled(.materials))

        let clamped = FocusSettings(workMinutes: 0, breakMinutes: 999, longBreakMinutes: -5, cyclesBeforeLongBreak: 1).clamped()
        XCTAssertEqual(clamped.workMinutes, 1)
        XCTAssertEqual(clamped.breakMinutes, 60)
        XCTAssertEqual(clamped.longBreakMinutes, 1)
        XCTAssertEqual(clamped.cyclesBeforeLongBreak, 2)
    }

    func testSettingsToggleModuleAndRoundTrip() throws {
        var settings = AppSettings()
        settings.setModule(.notes, enabled: false)
        XCTAssertFalse(settings.isEnabled(.notes))
        XCTAssertTrue(settings.isEnabled(.planner))

        settings.setModule(.notes, enabled: true)
        XCTAssertEqual(settings.enabledModules, AppModule.allCases)

        var focus = settings.focus
        focus.workMinutes = 40
        settings.focus = focus
        settings.appearance = .dark
        settings.accentPalette = .orange
        XCTAssertEqual(AppearanceMode.dark.displayTitle(for: .ru), "Тёмная")
        XCTAssertEqual(AccentPalette.orange.displayTitle(for: .en), "Orange")

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("spog-settings-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try AppSettingsStore.save(settings, to: url)
        XCTAssertEqual(AppSettingsStore.load(from: url), settings)
        XCTAssertEqual(AppSettingsStore.load(from: url.appendingPathExtension("missing")), AppSettings())
    }

    // MARK: - Focus timer

    func testFocusSessionTransitionsToBreaksAndCountsCycles() {
        var session = FocusSession(settings: FocusSettings(workMinutes: 1, breakMinutes: 1, longBreakMinutes: 2, cyclesBeforeLongBreak: 2))
        XCTAssertEqual(session.phase, .work)
        XCTAssertEqual(session.remainingSeconds, 60)
        XCTAssertFalse(session.isRunning)

        // Ticks while paused do nothing.
        XCTAssertFalse(session.tick())
        XCTAssertEqual(session.remainingSeconds, 60)

        session.start()
        for _ in 0..<59 { XCTAssertFalse(session.tick()) }
        XCTAssertEqual(session.remainingSeconds, 1)
        XCTAssertTrue(session.tick())
        XCTAssertEqual(session.phase, .shortBreak)
        XCTAssertEqual(session.completedWorkCycles, 1)
        XCTAssertEqual(session.remainingSeconds, 60)

        for _ in 0..<60 { _ = session.tick() }
        XCTAssertEqual(session.phase, .work)

        for _ in 0..<60 { _ = session.tick() }
        XCTAssertEqual(session.phase, .longBreak)
        XCTAssertEqual(session.completedWorkCycles, 2)
        XCTAssertEqual(session.remainingSeconds, 120)
        XCTAssertEqual(session.cycleNumber, 1)
    }

    func testFocusSessionPauseSkipAndReset() {
        var session = FocusSession(settings: FocusSettings(workMinutes: 2, breakMinutes: 1, longBreakMinutes: 3, cyclesBeforeLongBreak: 2))
        session.start()
        _ = session.tick()
        XCTAssertEqual(session.remainingSeconds, 119)
        session.pause()
        _ = session.tick()
        XCTAssertEqual(session.remainingSeconds, 119)

        session.skip()
        XCTAssertEqual(session.phase, .shortBreak)
        XCTAssertEqual(session.completedWorkCycles, 0)
        XCTAssertFalse(session.isRunning)

        session.skip()
        XCTAssertEqual(session.phase, .work)
        XCTAssertEqual(session.remainingSeconds, 120)

        session.start()
        _ = session.tick()
        session.reset()
        XCTAssertEqual(session.phase, .work)
        XCTAssertEqual(session.remainingSeconds, 120)
        XCTAssertEqual(session.completedWorkCycles, 0)
        XCTAssertFalse(session.isRunning)
    }

    // MARK: - Notes

    func testNotesCreateUpdateFilterAndRemove() throws {
        var notes = NotesCollection()
        let first = try notes.addValidated(title: "Лекция 1", body: "Пределы и производные", date: Date(timeIntervalSince1970: 100))
        let second = try notes.addValidated(title: "", body: "Купить тетрадь\nИ ручку", date: Date(timeIntervalSince1970: 200))
        XCTAssertEqual(notes.notes.map(\.id), [second.id, first.id])
        XCTAssertEqual(second.effectiveTitle, "Купить тетрадь")
        XCTAssertEqual(notes.filtered(query: "производ").map(\.id), [first.id])
        XCTAssertEqual(notes.filtered(query: "ТЕТРАДЬ").map(\.id), [second.id])
        XCTAssertEqual(notes.filtered(query: "  ").count, 2)

        XCTAssertThrowsError(try notes.addValidated(title: " ", body: "\n")) { error in
            XCTAssertEqual(error as? NoteError, .empty)
        }

        var updated = second
        updated.title = "Список дел"
        updated.updatedAt = Date(timeIntervalSince1970: 300)
        try notes.updateValidated(updated)
        XCTAssertEqual(notes.notes.first?.title, "Список дел")

        var blank = updated
        blank.title = "  "
        blank.body = "\n"
        XCTAssertThrowsError(try notes.updateValidated(blank)) { error in
            XCTAssertEqual(error as? NoteError, .empty)
        }

        let missing = Note(id: UUID(), title: "Нет", body: "Нет")
        XCTAssertThrowsError(try notes.updateValidated(missing)) { error in
            XCTAssertEqual(error as? NoteError, .notFound)
        }

        XCTAssertTrue(notes.remove(id: first.id))
        XCTAssertFalse(notes.remove(id: first.id))
        XCTAssertEqual(notes.notes.count, 1)
    }

    func testNotesStoreRoundTrip() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("spog-notes-\(UUID().uuidString)/notes.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var notes = NotesCollection()
        _ = try notes.addValidated(title: "Идея", body: "Сделать планер", date: Date(timeIntervalSince1970: 1_800_000_000))
        try NotesStore.save(notes, to: url)
        let loaded = NotesStore.load(from: url)
        XCTAssertEqual(loaded.notes.count, 1)
        XCTAssertEqual(loaded.notes.first?.title, "Идея")
        XCTAssertEqual(loaded.notes.first?.updatedAt, Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertTrue(NotesStore.load(from: url.appendingPathExtension("missing")).notes.isEmpty)
    }

    // MARK: - Materials

    func testMaterialsAddRenameCategorizeAndRemove() throws {
        var library = MaterialsLibrary()
        let submission = try library.addFolder(name: "Лабораторные по физике", path: "/tmp/labs/../labs/physics", category: .submission)
        XCTAssertEqual(submission.path, "/tmp/labs/physics")
        let theory = try library.addFolder(name: "Теория к экзамену", path: "/tmp/theory", category: .theory)
        XCTAssertEqual(library.folders.count, 2)
        XCTAssertEqual(library.folders(in: .theory).map(\.id), [theory.id])

        XCTAssertThrowsError(try library.addFolder(name: "Дубль", path: "/tmp/labs/physics")) { error in
            XCTAssertEqual(error as? MaterialError, .duplicate)
        }
        XCTAssertThrowsError(try library.addFolder(name: " ", path: "/tmp/x")) { error in
            XCTAssertEqual(error as? MaterialError, .emptyName)
        }
        XCTAssertThrowsError(try library.addFolder(name: "X", path: "  ")) { error in
            XCTAssertEqual(error as? MaterialError, .emptyPath)
        }

        try library.rename(id: submission.id, name: "Физика: лабы")
        XCTAssertEqual(library.folder(id: submission.id)?.name, "Физика: лабы")
        try library.setCategory(id: submission.id, category: .other)
        XCTAssertEqual(library.folder(id: submission.id)?.category, .other)

        XCTAssertThrowsError(try library.rename(id: submission.id, name: " ")) { error in
            XCTAssertEqual(error as? MaterialError, .emptyName)
        }
        XCTAssertThrowsError(try library.rename(id: UUID(), name: "X")) { error in
            XCTAssertEqual(error as? MaterialError, .notFound)
        }
        XCTAssertThrowsError(try library.setCategory(id: UUID(), category: .theory)) { error in
            XCTAssertEqual(error as? MaterialError, .notFound)
        }

        XCTAssertTrue(library.remove(id: submission.id))
        XCTAssertFalse(library.remove(id: submission.id))
        XCTAssertNil(library.folder(id: submission.id))
    }

    func testMaterialsStoreRoundTripAndCategoryFallback() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("spog-materials-\(UUID().uuidString)/materials.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var library = MaterialsLibrary()
        _ = try library.addFolder(name: "Теория", path: "/tmp/theory", category: .theory, bookmark: Data([1, 2, 3]), date: Date(timeIntervalSince1970: 1_800_000_000))
        try MaterialsStore.save(library, to: url)
        let loaded = MaterialsStore.load(from: url)
        XCTAssertEqual(loaded, library)
        XCTAssertEqual(loaded.folders.first?.bookmark, Data([1, 2, 3]))
        XCTAssertTrue(MaterialsStore.load(from: url.appendingPathExtension("missing")).folders.isEmpty)

        // Older files without a category decode as submission materials.
        let legacy = """
        {"folders":[{"id":"\(UUID().uuidString)","name":"Old","path":"/tmp/old","addedAt":"2026-01-01T00:00:00Z"}]}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(MaterialsLibrary.self, from: Data(legacy.utf8))
        XCTAssertEqual(decoded.folders.first?.category, .submission)
    }

    func testLocalizationForNewModules() {
        let ru = PlannerStrings(language: .ru)
        let en = PlannerStrings(language: .en)
        XCTAssertEqual(ru.moduleMaterials, "Материалы")
        XCTAssertEqual(en.moduleMaterials, "Materials")
        XCTAssertEqual(ru.materialsCategoryTheory, "Подготовка к теории")
        XCTAssertEqual(en.materialsCategoryTheory, "Theory prep")
        XCTAssertEqual(ru.moduleFocus, "Фокус")
        XCTAssertEqual(en.moduleNotes, "Notes")
        XCTAssertEqual(ru.materialsAdded("Физика"), "Папка подключена: Физика")
        XCTAssertEqual(en.focusCycle(2, of: 4), "Session 2 of 4")
        XCTAssertEqual(MaterialCategory.theory.displayTitle(for: .ru), "Подготовка к теории")
        XCTAssertEqual(MaterialCategory.theory.displayTitle(for: .en), "Theory prep")
    }
}
