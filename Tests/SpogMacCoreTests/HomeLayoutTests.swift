import XCTest

@testable import SpogMacCore

final class HomeLayoutTests: XCTestCase {
    func testDefaultOrderContainsEveryPanelOnce() {
        var seen = Set<HomePanel>()
        for panel in HomePanel.defaultOrder {
            XCTAssertTrue(seen.insert(panel).inserted, "Duplicate panel \(panel)")
        }
        XCTAssertEqual(seen, Set(HomePanel.allCases))
        XCTAssertEqual(HomeLayoutSettings().order, HomePanel.defaultOrder)
        XCTAssertTrue(HomeLayoutSettings().isDefault)
        for panel in HomePanel.allCases {
            XCTAssertFalse(panel.title(for: .ru).isEmpty)
            XCTAssertFalse(panel.title(for: .en).isEmpty)
            XCTAssertGreaterThanOrEqual(panel.widthWeight, 1)
            XCTAssertLessThanOrEqual(panel.widthWeight, 3)
        }
    }

    func testNormalizesOrderWithDuplicatesAndMissingPanels() {
        let normalized = HomeLayoutSettings.normalized([.focusCard, .focusCard, .stats, .quote])
        XCTAssertEqual(normalized.count, HomePanel.allCases.count)
        XCTAssertEqual(Array(normalized.prefix(3)), [.focusCard, .stats, .quote])
        let remaining = Array(normalized.dropFirst(3))
        XCTAssertEqual(remaining, HomePanel.defaultOrder.filter { ![HomePanel.focusCard, .stats, .quote].contains($0) })
    }

    func testMoveUpDownRespectBounds() {
        var layout = HomeLayoutSettings()
        XCTAssertEqual(layout.order.first, .stats)
        layout.moveUp(.stats)
        XCTAssertEqual(layout.order.first, .stats)
        layout.moveDown(.stats)
        XCTAssertEqual(layout.order.prefix(2), [.deadlines, .stats])
        layout.moveDown(.stats)
        XCTAssertEqual(layout.order.prefix(3), [.deadlines, .todayPlan, .stats])
        layout.moveUp(.stats)
        XCTAssertEqual(layout.order.prefix(3), [.deadlines, .stats, .todayPlan])
        layout.moveDown(.studyOverview)
        XCTAssertEqual(layout.order.last, .studyOverview)
        layout.moveUp(.studyOverview)
        XCTAssertEqual(layout.order.suffix(2), [.studyOverview, .materialsCard])
    }

    func testHideShowAndReset() {
        var layout = HomeLayoutSettings()
        layout.toggleHidden(.quote)
        layout.toggleHidden(.stats)
        XCTAssertEqual(layout.hidden, [.quote, .stats])
        XCTAssertFalse(layout.visiblePanels.contains(.quote))
        XCTAssertFalse(layout.visiblePanels.contains(.stats))
        XCTAssertEqual(layout.visiblePanels.count, HomePanel.allCases.count - 2)
        layout.setHidden(.quote, false)
        XCTAssertTrue(layout.visiblePanels.contains(.quote))
        XCTAssertFalse(layout.isDefault)
        layout.reset()
        XCTAssertTrue(layout.isDefault)
        XCTAssertTrue(layout.visiblePanels == HomePanel.defaultOrder)
    }

    func testTolerantDecodingIgnoresUnknownAndFillsMissing() throws {
        let json = """
        {"order":["quote","futurePanel","focusCard"],"hidden":["notesCard","gone"]}
        """
        let layout = try JSONDecoder().decode(HomeLayoutSettings.self, from: Data(json.utf8))
        XCTAssertEqual(Array(layout.order.prefix(2)), [.quote, .focusCard])
        XCTAssertEqual(layout.order.count, HomePanel.allCases.count)
        XCTAssertEqual(layout.hidden, [.notesCard])
        let empty = try JSONDecoder().decode(HomeLayoutSettings.self, from: Data("{}".utf8))
        XCTAssertTrue(empty.isDefault)
    }

    func testPersistsThroughAppSettingsAndOldSettingsDecodeDefault() throws {
        var settings = AppSettings()
        settings.home.moveUp(.quote)
        settings.home.toggleHidden(.materialsCard)
        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(decoded.home, settings.home)
        XCTAssertEqual(Array(decoded.home.order.prefix(4)), [.stats, .deadlines, .quote, .todayPlan])
        XCTAssertTrue(decoded.home.hidden.contains(.materialsCard))

        let old = Data("{\"enabledModules\":[\"planner\"],\"appearance\":\"dark\"}".utf8)
        let oldSettings = try JSONDecoder().decode(AppSettings.self, from: old)
        XCTAssertTrue(oldSettings.home.isDefault)
    }

    func testGroupedRowsMatchesWeights() {
        let rows = HomePanel.groupedRows(HomePanel.defaultOrder)
        XCTAssertEqual(rows.first, [.stats])
        XCTAssertEqual(rows[1], [.deadlines])
        XCTAssertEqual(rows[2], [.todayPlan, .quote])
        XCTAssertEqual(rows[3], [.quickNote, .plannerCard, .focusCard])
        XCTAssertEqual(rows[4], [.notesCard, .materialsCard])
        XCTAssertEqual(rows.last, [.studyOverview])
        XCTAssertEqual(rows.flatMap { $0 }, HomePanel.defaultOrder)
        XCTAssertTrue(HomePanel.groupedRows([]).isEmpty)
    }

    func testMoveTakesTargetSlotInBothDirections() {
        var layout = HomeLayoutSettings(order: [.stats, .quote, .focusCard, .notesCard], hidden: [])
        layout.move(.stats, over: .focusCard)
        XCTAssertEqual(Array(layout.order.prefix(4)), [.quote, .focusCard, .stats, .notesCard])
        layout.move(.notesCard, over: .quote)
        XCTAssertEqual(Array(layout.order.prefix(4)), [.notesCard, .quote, .focusCard, .stats])
        XCTAssertEqual(Set(layout.order), Set(HomePanel.allCases))
        XCTAssertFalse(layout.canMove(.quote, over: .quote))
        let before = layout.order
        layout.move(.quote, over: .quote)
        XCTAssertEqual(layout.order, before)
    }
}
