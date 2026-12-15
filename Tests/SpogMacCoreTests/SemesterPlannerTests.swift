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
}
