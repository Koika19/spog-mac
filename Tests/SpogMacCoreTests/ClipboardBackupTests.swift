import Foundation
import XCTest

@testable import SpogMacCore

final class ClipboardBackupTests: XCTestCase {
    func testRoundTrip() throws {
        let date = Date(timeIntervalSince1970: 100)
        let item = ClipboardItem(text: "a", copiedAt: date)
        let backup = ClipboardBackup(
            exportedAt: date,
            history: ClipboardHistory(items: [item]),
            collection: ClipboardCollection(entries: [item])
        )
        let data = try ClipboardBackupStore.data(for: backup)
        XCTAssertEqual(try ClipboardBackupStore.backup(from: data), backup)
    }

    func testRejectsUnsupportedVersions() throws {
        for version in [0, ClipboardBackup.currentVersion + 1] {
            let backup = ClipboardBackup(version: version, history: ClipboardHistory())
            let data = try ClipboardBackupStore.data(for: backup)
            XCTAssertThrowsError(try ClipboardBackupStore.backup(from: data)) {
                XCTAssertEqual($0 as? ClipboardBackupError, .unsupportedVersion(version))
            }
        }
    }

    func testRejectsOversizeFileBeforeJSONDecoding() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }

        let data = Data(repeating: 0, count: ClipboardJSON.maximumFileBytes + 1)
        XCTAssertThrowsError(try ClipboardBackupStore.backup(from: data)) {
            XCTAssertEqual($0 as? ClipboardBackupError, .fileTooLarge)
        }
        try data.write(to: url)
        XCTAssertThrowsError(try ClipboardBackupStore.read(from: url)) {
            XCTAssertEqual($0 as? ClipboardBackupError, .fileTooLarge)
        }
    }
}
