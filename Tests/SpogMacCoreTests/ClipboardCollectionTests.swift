import Foundation
import XCTest

@testable import SpogMacCore

final class ClipboardCollectionTests: XCTestCase {
    func testCollectionOrderAndRemoval() {
        var collection = ClipboardCollection()
        let first = ClipboardItem(text: "a", copiedAt: Date(timeIntervalSince1970: 200))
        let second = ClipboardItem(text: "b", copiedAt: Date(timeIntervalSince1970: 100))
        XCTAssertTrue(collection.append(first))
        XCTAssertTrue(collection.append(second))
        XCTAssertFalse(collection.append(first))
        XCTAssertEqual(collection.combinedText, "a\nb")
        XCTAssertTrue(collection.remove(id: first.id))
        XCTAssertFalse(collection.remove(id: first.id))
        XCTAssertEqual(collection.combinedText, "b")
        collection.clear()
        XCTAssertTrue(collection.isEmpty)
    }

    func testCollectionLimit() {
        let items = (0..<ClipboardCollection.maximumEntries).map { ClipboardItem(text: "\($0)") }
        var collection = ClipboardCollection(entries: items)
        XCTAssertFalse(collection.append(ClipboardItem(text: "extra")))
        XCTAssertEqual(collection.entries, items)
    }
}
