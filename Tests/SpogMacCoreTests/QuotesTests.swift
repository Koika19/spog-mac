import XCTest
@testable import SpogMacCore

final class QuotesTests: XCTestCase {
    func testNonEmptyInBothLanguages() {
        for index in 0..<30 {
            XCTAssertFalse(SpogQuotes.quote(dayIndex: index, language: .ru).isEmpty)
            XCTAssertFalse(SpogQuotes.quote(dayIndex: index, language: .en).isEmpty)
        }
    }

    func testWrapsInBothDirections() {
        XCTAssertEqual(SpogQuotes.quote(dayIndex: SpogQuotes.en.count, language: .en), SpogQuotes.en.first)
        XCTAssertEqual(SpogQuotes.quote(dayIndex: -1, language: .ru), SpogQuotes.ru.last)
        XCTAssertFalse(SpogQuotes.quote(dayIndex: .min, language: .ru).isEmpty)
    }

    func testTodayIndexUsesProvidedCalendar() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let date = try XCTUnwrap(calendar.date(from: DateComponents(year: 2028, month: 3, day: 1)))
        XCTAssertEqual(SpogQuotes.todayIndex(date: date, calendar: calendar), 61)
        XCTAssertGreaterThan(SpogQuotes.todayIndex(), 0)
    }
}
