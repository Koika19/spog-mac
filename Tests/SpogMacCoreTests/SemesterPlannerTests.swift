import Foundation
import XCTest
@testable import SpogMacCore

final class SemesterPlannerTests: XCTestCase {
    func testPriorityTasksIncludesSeventhDayEveningAndExcludesEighthDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 3 * 3600)!
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 10))!
        let seventhDayEvening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 23, minute: 59))!
        let eighthDayMidnight = calendar.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 0, minute: 0))!

        var planner = SemesterPlanner(semesterName: "Осенний семестр")
        let exam = StudyTask(course: "Матанализ", title: "Экзамен", kind: .exam, dueDate: seventhDayEvening)
        let coursework = StudyTask(course: "Программирование", title: "Курсовая", kind: .coursework, dueDate: today)
        let laterTest = StudyTask(course: "Физика", title: "Зачёт", kind: .test, dueDate: eighthDayMidnight)

        XCTAssertTrue(planner.addTask(exam))
        XCTAssertTrue(planner.addTask(coursework))
        XCTAssertTrue(planner.addTask(laterTest))

        let thisWeek = planner.priorityTasks(from: today, daysAhead: 7, calendar: calendar)
        XCTAssertEqual(thisWeek.map(\.title), ["Курсовая", "Экзамен"])

        planner.setStatus(taskID: coursework.id, status: .inProgress)
        XCTAssertEqual(planner.priorityTasks(from: today, daysAhead: 7, calendar: calendar).count, 2)

        planner.markDone(taskID: coursework.id)
        XCTAssertEqual(planner.priorityTasks(from: today, daysAhead: 7, calendar: calendar).map(\.title), ["Экзамен"])

        planner.setStatus(taskID: coursework.id, status: .pending)
        XCTAssertEqual(planner.priorityTasks(from: today, daysAhead: 7, calendar: calendar).count, 2)
    }

    func testRejectsEmptyTitlesAndDuplicates() {
        let now = Date()
        var planner = SemesterPlanner(semesterName: "Семестр")
        XCTAssertThrowsError(try planner.addTaskValidated(StudyTask(course: "   ", title: "Экзамен", kind: .exam, dueDate: now))) {
            XCTAssertEqual($0 as? AddTaskError, .emptyCourse)
        }
        XCTAssertThrowsError(try planner.addTaskValidated(StudyTask(course: "Физика", title: "  ", kind: .test, dueDate: now))) {
            XCTAssertEqual($0 as? AddTaskError, .emptyTitle)
        }

        let task = StudyTask(course: " Физика ", title: " Зачёт ", kind: .test, dueDate: now)
        XCTAssertTrue(planner.addTask(task))
        XCTAssertThrowsError(try planner.addTaskValidated(StudyTask(course: "Физика", title: "Зачёт", kind: .test, dueDate: now))) {
            XCTAssertEqual($0 as? AddTaskError, .duplicate)
        }
        XCTAssertEqual(planner.courses, ["Физика"])
    }

    func testStoreSavesStatusAndBacksUpCorruptedFile() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let fileURL = tempDir.appendingPathComponent("planner.json")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        var planner = SemesterPlanner(semesterName: "Весна")
        let task = StudyTask(course: "История", title: "Зачёт", kind: .test, dueDate: Date(timeIntervalSince1970: 1_800_000_000), status: .inProgress)
        planner.addTask(task)
        try SemesterPlannerStore.save(planner, to: fileURL)

        let rawJSON = try String(contentsOf: fileURL, encoding: .utf8)
        XCTAssertTrue(rawJSON.contains("\"inProgress\""))
        XCTAssertTrue(rawJSON.contains("\"test\""))

        let loaded = SemesterPlannerStore.loadResult(from: fileURL)
        XCTAssertNil(loaded.warning)
        XCTAssertEqual(loaded.planner.tasks.first?.status, .inProgress)

        try Data("not-json".utf8).write(to: fileURL)
        let fallback = SemesterPlannerStore.loadResult(from: fileURL, defaultSemester: "Резерв")
        XCTAssertEqual(fallback.planner.semesterName, "Резерв")
        XCTAssertNotNil(fallback.warning)
        XCTAssertNotNil(fallback.backupURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: fallback.backupURL!.path))
    }

    func testDecodesLegacyRussianEnumValues() throws {
        let legacyJSON = """
        {
          "semesterName": "Осень",
          "courses": ["Матанализ"],
          "tasks": [
            {
              "id": "00000000-0000-0000-0000-000000000001",
              "course": "Матанализ",
              "title": "Экзамен",
              "kind": "Экзамен",
              "dueDate": "2026-12-20T10:00:00Z",
              "status": "В работе"
            }
          ]
        }
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(SemesterPlanner.self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(decoded.tasks.first?.kind, .exam)
        XCTAssertEqual(decoded.tasks.first?.status, .inProgress)
    }

    func testUpdatesTaskAndRejectsMissingOrDuplicate() throws {
        var planner = SemesterPlanner(semesterName: "Осенний семестр")
        let date1 = Date(timeIntervalSince1970: 1_800_000_000)
        let date2 = Date(timeIntervalSince1970: 1_800_100_000)
        let first = StudyTask(course: "Матанализ", title: "Экзамен", kind: .exam, dueDate: date1)
        let second = StudyTask(course: "Физика", title: "Зачёт", kind: .test, dueDate: date2)
        try planner.addTaskValidated(first)
        try planner.addTaskValidated(second)

        let updated = StudyTask(
            id: first.id,
            course: "Программирование",
            title: "Курсовая",
            kind: .coursework,
            dueDate: date2,
            status: .inProgress
        )
        try planner.updateTaskValidated(updated)
        XCTAssertEqual(planner.tasks.first(where: { $0.id == first.id }), updated)
        XCTAssertTrue(planner.courses.contains("Программирование"))

        let duplicate = StudyTask(
            id: second.id,
            course: updated.course,
            title: updated.title,
            kind: updated.kind,
            dueDate: updated.dueDate
        )
        XCTAssertThrowsError(try planner.updateTaskValidated(duplicate)) { error in
            XCTAssertEqual(error as? AddTaskError, .duplicate)
        }

        let missing = StudyTask(
            id: UUID(),
            course: "Химия",
            title: "Тест",
            kind: .test,
            dueDate: date1
        )
        XCTAssertThrowsError(try planner.updateTaskValidated(missing)) { error in
            XCTAssertEqual(error as? AddTaskError, .notFound)
        }
    }

    func testRemovesTaskByID() throws {
        var planner = SemesterPlanner(semesterName: "Осенний семестр")
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let first = StudyTask(course: "Матанализ", title: "Экзамен", kind: .exam, dueDate: date)
        let second = StudyTask(course: "Физика", title: "Зачёт", kind: .test, dueDate: date)
        try planner.addTaskValidated(first)
        try planner.addTaskValidated(second)

        XCTAssertTrue(planner.removeTask(taskID: first.id))
        XCTAssertEqual(planner.tasks, [second])
        XCTAssertFalse(planner.removeTask(taskID: first.id))
    }

    func testUnreadableFileBlocksOverwrite() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // Passing a directory URL triggers a read error in Data(contentsOf:).
        let result = SemesterPlannerStore.loadResult(from: tempDir)
        XCTAssertFalse(result.canOverwriteStorage)
        XCTAssertNotNil(result.warning)
        XCTAssertNil(result.backupURL)
    }

    func testResolvesLanguageFromLocaleWithEnglishFallback() {
        XCTAssertEqual(AppLanguage.resolve(locale: Locale(identifier: "ru_RU")), .ru)
        XCTAssertEqual(AppLanguage.resolve(locale: Locale(identifier: "ru")), .ru)
        XCTAssertEqual(AppLanguage.resolve(locale: Locale(identifier: "en_US")), .en)
        XCTAssertEqual(AppLanguage.resolve(locale: Locale(identifier: "de_DE")), .en)
        XCTAssertEqual(AppLanguage.resolve(locale: Locale(identifier: "tr_TR")), .en)
    }

    func testMissingRussianKeyFallsBackToEnglish() {
        let fallback = Localization.text(
            "test.onlyEnglish",
            language: .ru,
            russian: [:],
            english: ["test.onlyEnglish": "English fallback"]
        )
        XCTAssertEqual(fallback, "English fallback")

        let keyFallback = Localization.text("test.missing", language: .en, russian: [:], english: [:])
        XCTAssertEqual(keyFallback, "test.missing")
    }

    func testPlannerStringsForRussianAndEnglish() {
        let ru = PlannerStrings.forLocale(Locale(identifier: "ru_RU"))
        let en = PlannerStrings.forLocale(Locale(identifier: "en_US"))
        let de = PlannerStrings.forLocale(Locale(identifier: "de_DE"))

        XCTAssertEqual(ru.windowTitle, "Spog Mac — Планер семестра")
        XCTAssertEqual(en.windowTitle, "Spog Mac — Semester Planner")
        XCTAssertEqual(de.windowTitle, en.windowTitle)
        XCTAssertEqual(ru.addButton, "Добавить")
        XCTAssertEqual(en.addButton, "Add")
        XCTAssertEqual(ru.defaultSemester, "Текущий семестр")
        XCTAssertEqual(en.defaultSemester, "Current Semester")
        XCTAssertEqual(ru.addedMessage(course: "Физика", title: "Зачёт"), "Добавлено: Физика — Зачёт")
        XCTAssertEqual(en.addedMessage(course: "Physics", title: "Test"), "Added: Physics — Test")

        XCTAssertEqual(AssessmentKind.exam.displayTitle(for: .ru), "Экзамен")
        XCTAssertEqual(AssessmentKind.exam.displayTitle(for: .en), "Exam")
        XCTAssertEqual(TaskStatus.inProgress.displayTitle(for: .ru), "В работе")
        XCTAssertEqual(TaskStatus.inProgress.displayTitle(for: .en), "In Progress")
    }

    func testStoreWarningsUseRequestedLocale() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let fileURL = tempDir.appendingPathComponent("planner.json")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        try Data("not-json".utf8).write(to: fileURL)

        let ru = SemesterPlannerStore.loadResult(from: fileURL, locale: Locale(identifier: "ru_RU"))
        XCTAssertEqual(ru.planner.semesterName, "Текущий семестр")
        XCTAssertTrue(ru.warning?.contains("Файл расписания повреждён") == true)

        let en = SemesterPlannerStore.loadResult(from: fileURL, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(en.planner.semesterName, "Current Semester")
        XCTAssertTrue(en.warning?.contains("Planner file corrupted") == true)
    }
}
