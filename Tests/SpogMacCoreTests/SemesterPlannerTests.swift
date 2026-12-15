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
        XCTAssertFalse(planner.addTask(StudyTask(course: "   ", title: "Экзамен", kind: .exam, dueDate: now)))
        XCTAssertFalse(planner.addTask(StudyTask(course: "Физика", title: "  ", kind: .test, dueDate: now)))

        let task = StudyTask(course: " Физика ", title: " Зачёт ", kind: .test, dueDate: now)
        XCTAssertTrue(planner.addTask(task))
        XCTAssertFalse(planner.addTask(StudyTask(course: "Физика", title: "Зачёт", kind: .test, dueDate: now)))
        XCTAssertEqual(planner.courses, ["Физика"])
    }

    func testStoreSavesAndHandlesCorruptedData() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let fileURL = tempDir.appendingPathComponent("planner.json")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        var planner = SemesterPlanner(semesterName: "Весна")
        planner.addTask(StudyTask(course: "История", title: "Зачёт", kind: .test, dueDate: Date(timeIntervalSince1970: 1_800_000_000)))
        try SemesterPlannerStore.save(planner, to: fileURL)

        let loaded = SemesterPlannerStore.load(from: fileURL)
        XCTAssertEqual(loaded.semesterName, "Весна")
        XCTAssertEqual(loaded.tasks.count, 1)

        try Data("not-json".utf8).write(to: fileURL)
        let fallback = SemesterPlannerStore.load(from: fileURL, defaultSemester: "Резерв")
        XCTAssertEqual(fallback.semesterName, "Резерв")
        XCTAssertTrue(fallback.tasks.isEmpty)
    }
}
