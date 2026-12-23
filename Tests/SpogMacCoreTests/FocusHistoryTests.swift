import XCTest

@testable import SpogMacCore

final class FocusHistoryTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func testAddKeepsNewestFirstAndTrimsOldest() {
        var history = FocusHistory()
        let base = date(2026, 12, 1)
        for offset in 0..<(FocusHistory.maxRecords + 5) {
            let moment = base.addingTimeInterval(Double(offset) * 3600)
            history.add(FocusRecord(completedAt: moment, minutes: 25))
        }
        XCTAssertEqual(history.records.count, FocusHistory.maxRecords)
        XCTAssertEqual(history.records.first?.completedAt, base.addingTimeInterval(Double(FocusHistory.maxRecords + 4) * 3600))
        XCTAssertEqual(history.records.last?.completedAt, base.addingTimeInterval(5 * 3600))
    }

    func testTotalsAndPerDayAggregation() {
        var history = FocusHistory()
        history.add(FocusRecord(completedAt: date(2026, 12, 23, hour: 10), minutes: 25, taskTitle: "Лекция", course: "Math"))
        history.add(FocusRecord(completedAt: date(2026, 12, 23, hour: 15), minutes: 20))
        history.add(FocusRecord(completedAt: date(2026, 12, 22, hour: 9), minutes: 50))

        XCTAssertEqual(history.totalSessions, 3)
        XCTAssertEqual(history.totalMinutes, 95)
        XCTAssertEqual(history.minutes(on: date(2026, 12, 23), calendar: calendar), 45)
        XCTAssertEqual(history.sessions(on: date(2026, 12, 23), calendar: calendar), 2)
        XCTAssertEqual(history.minutes(on: date(2026, 12, 21), calendar: calendar), 0)
    }

    func testLastDaysIsChronologicalAndIncludesToday() {
        var history = FocusHistory()
        history.add(FocusRecord(completedAt: date(2026, 12, 23, hour: 10), minutes: 25))
        history.add(FocusRecord(completedAt: date(2026, 12, 18, hour: 10), minutes: 15))
        let days = history.lastDays(7, endingAt: date(2026, 12, 23, hour: 18), calendar: calendar)
        XCTAssertEqual(days.count, 7)
        XCTAssertEqual(days.first?.date, date(2026, 12, 17, hour: 0))
        XCTAssertEqual(days.last?.date, date(2026, 12, 23, hour: 0))
        XCTAssertEqual(days.last?.minutes, 25)
        XCTAssertEqual(days.last?.sessions, 1)
        XCTAssertEqual(days[1].minutes, 15)
        XCTAssertEqual(history.minutesInLastWeek(asOf: date(2026, 12, 23, hour: 18), calendar: calendar), 40)
        XCTAssertTrue(history.lastDays(0, endingAt: date(2026, 12, 23), calendar: calendar).isEmpty)
    }

    func testStreakCountsConsecutiveDaysAndSurvivesEmptyToday() {
        var history = FocusHistory()
        history.add(FocusRecord(completedAt: date(2026, 12, 20), minutes: 25))
        history.add(FocusRecord(completedAt: date(2026, 12, 21), minutes: 25))
        history.add(FocusRecord(completedAt: date(2026, 12, 22), minutes: 25))
        // Today (23rd) has no session yet: yesterday's streak is still alive.
        XCTAssertEqual(history.currentStreak(asOf: date(2026, 12, 23, hour: 9), calendar: calendar), 3)
        history.add(FocusRecord(completedAt: date(2026, 12, 23, hour: 10), minutes: 25))
        XCTAssertEqual(history.currentStreak(asOf: date(2026, 12, 23, hour: 18), calendar: calendar), 4)
        // A full missed day breaks the streak.
        XCTAssertEqual(history.currentStreak(asOf: date(2026, 12, 25, hour: 9), calendar: calendar), 0)
        XCTAssertEqual(FocusHistory().currentStreak(asOf: date(2026, 12, 23), calendar: calendar), 0)
    }

    func testStoreRoundTripAndTolerantDecoding() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("focus-history-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        var history = FocusHistory()
        history.add(FocusRecord(completedAt: date(2026, 12, 23), minutes: 30, taskTitle: "Essay", course: "History"))
        try FocusHistoryStore.save(history, to: url)
        let loaded = FocusHistoryStore.load(from: url)
        XCTAssertEqual(loaded.records.count, 1)
        XCTAssertEqual(loaded.records.first?.minutes, 30)
        XCTAssertEqual(loaded.records.first?.taskTitle, "Essay")
        XCTAssertEqual(loaded.records.first?.course, "History")

        let legacy = Data("{\"records\":[{\"completedAt\":\"2026-12-23T10:00:00Z\",\"minutes\":25}]}".utf8)
        try legacy.write(to: url)
        let decoded = FocusHistoryStore.load(from: url)
        XCTAssertEqual(decoded.records.count, 1)
        XCTAssertNil(decoded.records.first?.taskTitle)

        let empty = Data("{}".utf8)
        try empty.write(to: url)
        XCTAssertTrue(FocusHistoryStore.load(from: url).records.isEmpty)
        XCTAssertTrue(FocusHistoryStore.load(from: url.appendingPathExtension("missing")).records.isEmpty)
    }
}
