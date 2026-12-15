import Foundation
import XCTest
@testable import SpogMacCore

final class SemesterPlannerTests: XCTestCase {
    func testPriorityTasksFiltersDoneAndOutOfRangeItems() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 15))!
        let inThreeDays = calendar.date(byAdding: .day, value: 3, to: today)!
        let inTenDays = calendar.date(byAdding: .day, value: 10, to: today)!

        var planner = SemesterPlanner(semesterName: "Осенний семестр")
        let exam = StudyTask(course: "Матанализ", title: "Экзамен", kind: .exam, dueDate: inThreeDays)
        let coursework = StudyTask(course: "Программирование", title: "Курсовая", kind: .coursework, dueDate: today)
        let laterTest = StudyTask(course: "Физика", title: "Зачёт", kind: .test, dueDate: inTenDays)

        planner.addTask(exam)
        planner.addTask(coursework)
        planner.addTask(laterTest)

        let thisWeek = planner.priorityTasks(from: today, daysAhead: 7, calendar: calendar)
        XCTAssertEqual(thisWeek.map(\.title), ["Курсовая", "Экзамен"])

        planner.markDone(taskID: coursework.id)
        let remaining = planner.priorityTasks(from: today, daysAhead: 7, calendar: calendar)
        XCTAssertEqual(remaining.map(\.title), ["Экзамен"])
        XCTAssertEqual(planner.courses, ["Матанализ", "Программирование", "Физика"])
    }
}
