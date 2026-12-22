import Foundation
import XCTest

@testable import SpogMacCore

final class ClipboardTests: XCTestCase {
    func testHistoryDeduplicatesSortsAndLimitsItems() {
        var history = ClipboardHistory()
        let early = Date(timeIntervalSince1970: 100)
        let late = Date(timeIntervalSince1970: 200)
        XCTAssertTrue(history.add("a", at: early))
        XCTAssertTrue(history.add(" a ", at: late))
        XCTAssertEqual(history.items.map(\.copiedAt), [late])
        XCTAssertTrue(history.add("b", at: early, maxItems: 1))
        XCTAssertEqual(history.items.map(\.text), ["a"])
        XCTAssertTrue(history.prune(olderThan: late.addingTimeInterval(1)))
        XCTAssertTrue(history.items.isEmpty)
    }

    func testHistoryRejectsBlankAndOversizeText() {
        var history = ClipboardHistory()
        XCTAssertFalse(history.add("  \n"))
        XCTAssertFalse(history.add(String(repeating: "б", count: ClipboardItem.maximumTextBytes)))
        XCTAssertTrue(history.items.isEmpty)
    }

    func testSecretExclusions() {
        XCTAssertTrue(ClipboardSecretDetector.looksLikeSecret("my password is 123"))
        XCTAssertTrue(ClipboardSecretDetector.looksLikeSecret("Пароль: пример"))
        XCTAssertTrue(ClipboardSecretDetector.looksLikeSecret("eyJhbGci.fixture.signature"))
        XCTAssertFalse(ClipboardSecretDetector.looksLikeSecret("Купить молоко"))
        for type in ClipboardSecretDetector.sensitiveTypes {
            XCTAssertTrue(ClipboardSecretDetector.shouldSkip(text: "x", types: [type], excludeSecrets: false))
        }
        XCTAssertFalse(ClipboardSecretDetector.shouldSkip(text: "password", types: [], excludeSecrets: false))
        XCTAssertTrue(ClipboardSecretDetector.shouldSkip(text: "password", types: [], excludeSecrets: true))
    }

    func testHistoryStoreRoundTrip() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let url = directory.appendingPathComponent("clipboard.json")
        defer { try? FileManager.default.removeItem(at: directory) }

        XCTAssertTrue(ClipboardStore.load(from: url).items.isEmpty)
        var history = ClipboardHistory()
        history.add("пример", at: Date(timeIntervalSince1970: 100))
        try ClipboardStore.save(history, to: url)
        XCTAssertEqual(ClipboardStore.load(from: url), history)
    }
}
