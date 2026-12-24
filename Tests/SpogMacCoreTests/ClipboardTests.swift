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

    func testClipboardSettingsDefaultOffPersistAndClamp() throws {
        let defaults = ClipboardSettings()
        XCTAssertFalse(defaults.isEnabled)
        XCTAssertEqual(defaults.retentionHours, 24)

        let legacy = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(legacy.clipboard, ClipboardSettings())
        XCTAssertFalse(legacy.clipboard.isEnabled)

        var settings = AppSettings()
        settings.clipboard = ClipboardSettings(isEnabled: true, retentionHours: 168)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: try JSONEncoder().encode(settings))
        XCTAssertTrue(decoded.clipboard.isEnabled)
        XCTAssertEqual(decoded.clipboard.retentionHours, 168)

        XCTAssertEqual(ClipboardSettings(retentionHours: 999).retentionHours, 24)
        XCTAssertEqual(ClipboardSettings(retentionHours: 1).retentionHours, 1)

        // Once enabled, the choice survives a fresh settings load.
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let url = directory.appendingPathComponent("settings.json")
        defer { try? FileManager.default.removeItem(at: directory) }
        try AppSettingsStore.save(settings, to: url)
        XCTAssertTrue(AppSettingsStore.load(from: url).clipboard.isEnabled)

        // Broken values fall back to off with the default retention.
        let broken = try JSONDecoder().decode(
            ClipboardSettings.self,
            from: Data(#"{"isEnabled":"yes","retentionHours":"week"}"#.utf8)
        )
        XCTAssertFalse(broken.isEnabled)
        XCTAssertEqual(broken.retentionHours, 24)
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
