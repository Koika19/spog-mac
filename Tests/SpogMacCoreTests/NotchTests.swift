import XCTest
@testable import SpogMacCore

final class NotchTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)

    func testDefaultSettingsEnableTopCenterOnly() {
        let settings = NotchSettings()
        XCTAssertTrue(settings.isEnabled)
        XCTAssertEqual(settings.triggers, [.topCenter])
        XCTAssertTrue(settings.isTriggerEnabled(.topCenter))
        XCTAssertFalse(settings.isTriggerEnabled(.bottomRight))
        XCTAssertTrue(settings.hasHoverTrigger)
    }

    func testSettingsNormalizeDeduplicatesAndOrder() {
        var settings = NotchSettings(triggers: [.bottomRight, .topLeft, .bottomRight, .fourFingerSwipe])
        XCTAssertEqual(settings.triggers, [.topLeft, .bottomRight, .fourFingerSwipe])
        settings.setTrigger(.topCenter, enabled: true)
        XCTAssertEqual(settings.triggers, [.topCenter, .topLeft, .bottomRight, .fourFingerSwipe])
        settings.setTrigger(.topLeft, enabled: false)
        XCTAssertFalse(settings.isTriggerEnabled(.topLeft))
        settings.setTrigger(.bottomRight, enabled: false)
        settings.setTrigger(.topCenter, enabled: false)
        settings.setTrigger(.fourFingerSwipe, enabled: false)
        XCTAssertTrue(settings.triggers.isEmpty)
        XCTAssertFalse(settings.hasHoverTrigger)
    }

    func testSettingsDecodeLegacyAndUnknownTriggers() throws {
        let legacy = try JSONDecoder().decode(NotchSettings.self, from: Data("{}".utf8))
        XCTAssertTrue(legacy.isEnabled)
        XCTAssertEqual(legacy.triggers, [.topCenter])

        let empty = try JSONDecoder().decode(NotchSettings.self, from: Data(#"{"isEnabled":false,"triggers":[]}"#.utf8))
        XCTAssertFalse(empty.isEnabled)
        XCTAssertTrue(empty.triggers.isEmpty)

        let unknown = try JSONDecoder().decode(
            NotchSettings.self,
            from: Data(#"{"isEnabled":true,"triggers":["bottomLeft","futureTrigger","topRight"]}"#.utf8)
        )
        XCTAssertEqual(unknown.triggers, [.topRight, .bottomLeft])
    }

    func testHoverZonesAreInsideScreenAndDetectPointer() {
        for trigger in NotchTrigger.allCases where trigger.isHover {
            guard let rect = NotchGeometry.hoverRect(for: trigger, in: screen) else {
                return XCTFail("Missing hover rect for \(trigger)")
            }
            XCTAssertTrue(screen.contains(rect), "Zone should stay inside the screen: \(trigger)")
            XCTAssertFalse(rect.isEmpty)
            XCTAssertTrue(NotchGeometry.isHovered(point: CGPoint(x: rect.midX, y: rect.midY), in: screen, triggers: [trigger]))
        }
        XCTAssertNil(NotchGeometry.hoverRect(for: .fourFingerSwipe, in: screen))
        XCTAssertFalse(
            NotchGeometry.isHovered(point: CGPoint(x: 720, y: 450), in: screen, triggers: NotchTrigger.allCases)
        )
    }

    func testTopCenterZoneIsCenteredAtTopEdge() {
        let rect = NotchGeometry.hoverRect(for: .topCenter, in: screen)!
        XCTAssertEqual(rect.midX, screen.midX, accuracy: 0.001)
        XCTAssertEqual(rect.maxY, screen.maxY, accuracy: 0.001)
        XCTAssertTrue(rect.contains(CGPoint(x: screen.midX, y: screen.maxY - 1)))
    }

    func testBottomCornerZonesSitInCorners() {
        let left = NotchGeometry.hoverRect(for: .bottomLeft, in: screen)!
        XCTAssertEqual(left.minX, screen.minX, accuracy: 0.001)
        XCTAssertEqual(left.minY, screen.minY, accuracy: 0.001)
        let right = NotchGeometry.hoverRect(for: .bottomRight, in: screen)!
        XCTAssertEqual(right.maxX, screen.maxX, accuracy: 0.001)
        XCTAssertEqual(right.minY, screen.minY, accuracy: 0.001)
        let topRight = NotchGeometry.hoverRect(for: .topRight, in: screen)!
        XCTAssertEqual(topRight.maxX, screen.maxX, accuracy: 0.001)
        XCTAssertEqual(topRight.maxY, screen.maxY, accuracy: 0.001)
    }

    func testPanelRectIsTopAnchoredAndClampsNarrowScreens() {
        let expanded = NotchGeometry.panelRect(in: screen, expanded: true)
        XCTAssertEqual(expanded.midX, screen.midX, accuracy: 0.001)
        XCTAssertEqual(expanded.maxY, screen.maxY, accuracy: 0.001)
        XCTAssertEqual(expanded.height, NotchGeometry.expandedHeight, accuracy: 0.001)
        XCTAssertLessThanOrEqual(expanded.width, NotchGeometry.maxExpandedWidth)

        let collapsed = NotchGeometry.panelRect(in: screen, expanded: false)
        XCTAssertEqual(collapsed.maxY, screen.maxY, accuracy: 0.001)
        XCTAssertEqual(collapsed.height, NotchGeometry.collapsedHeight, accuracy: 0.001)

        let narrow = CGRect(x: 0, y: 0, width: 300, height: 500)
        let smallExpanded = NotchGeometry.panelRect(in: narrow, expanded: true)
        XCTAssertLessThanOrEqual(smallExpanded.width, narrow.width)
        XCTAssertGreaterThanOrEqual(smallExpanded.minX, narrow.minX)
    }

    func testNotchSettingsPersistInAppSettings() throws {
        var settings = AppSettings()
        settings.notch = NotchSettings(isEnabled: true, triggers: [.topLeft, .bottomRight, .fourFingerSwipe])
        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(decoded.notch, settings.notch)

        let old = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(old.notch, NotchSettings())
    }
}
