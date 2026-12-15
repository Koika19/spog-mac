import XCTest
@testable import PlannerCore

final class PlannerScheduleTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(secondsFromGMT: 0)!
        return value
    }

    private func date(_ value: String) -> Date {
        ISO8601DateFormatter().date(from: value)!
    }

    func testTodayIncludesOverdueAndTodayButExcludesCompletedAndFuture() {
        let now = date("2026-12-15T12:00:00Z")
        let items = [
            PlannerItem(title: "overdue", course: "A", kind: .exam, dueDate: date("2026-12-14T12:00:00Z")),
            PlannerItem(title: "today", course: "A", kind: .test, dueDate: date("2026-12-15T15:00:00Z")),
            PlannerItem(title: "tomorrow", course: "B", kind: .exam, dueDate: date("2026-12-16T12:00:00Z")),
            PlannerItem(title: "done", course: "B", kind: .coursework, dueDate: date("2026-12-15T09:00:00Z"), status: .done)
        ]

        XCTAssertEqual(
            PlannerSchedule.today(in: items, now: now, calendar: calendar).map(\.title),
            ["overdue", "today"]
        )
    }

    func testThisWeekIncludesNextSevenDaysButNotTodayOrCompleted() {
        let now = date("2026-12-15T12:00:00Z")
        let items = [
            PlannerItem(title: "today", course: "A", kind: .exam, dueDate: date("2026-12-15T15:00:00Z")),
            PlannerItem(title: "tomorrow", course: "A", kind: .test, dueDate: date("2026-12-16T12:00:00Z")),
            PlannerItem(title: "day seven", course: "B", kind: .coursework, dueDate: date("2026-12-22T12:00:00Z")),
            PlannerItem(title: "day eight", course: "B", kind: .exam, dueDate: date("2026-12-23T12:00:00Z")),
            PlannerItem(title: "done", course: "B", kind: .exam, dueDate: date("2026-12-17T12:00:00Z"), status: .done)
        ]

        XCTAssertEqual(
            PlannerSchedule.thisWeek(in: items, now: now, calendar: calendar).map(\.title),
            ["tomorrow", "day seven"]
        )
    }
}
