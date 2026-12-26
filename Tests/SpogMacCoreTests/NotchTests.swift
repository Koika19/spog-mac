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
        // Notch / menu-bar band is covered, not only the top 9 pt strip.
        XCTAssertEqual(rect.height, 40, accuracy: 0.001)
        XCTAssertTrue(rect.contains(CGPoint(x: screen.midX, y: screen.maxY - 20)))
        XCTAssertTrue(rect.contains(CGPoint(x: screen.midX, y: screen.maxY - 38)))
        XCTAssertFalse(rect.contains(CGPoint(x: screen.midX, y: screen.maxY - 50)))
    }

    func testTopCenterZoneClampsToTinyScreenHeight() {
        let tiny = CGRect(x: 0, y: 0, width: 200, height: 24)
        let rect = NotchGeometry.hoverRect(for: .topCenter, in: tiny)!
        XCTAssertTrue(tiny.contains(rect))
        XCTAssertEqual(rect.height, 24, accuracy: 0.001)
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

    func testCompactExpandedPanelStaysSmall() {
        let expanded = NotchGeometry.panelRect(in: screen, expanded: true)
        XCTAssertEqual(expanded.width, 360, accuracy: 0.001)
        XCTAssertEqual(expanded.height, 204, accuracy: 0.001)
        XCTAssertLessThanOrEqual(expanded.width * expanded.height, 360 * 204)

        let narrow = CGRect(x: 0, y: 0, width: 300, height: 500)
        let small = NotchGeometry.panelRect(in: narrow, expanded: true)
        XCTAssertLessThanOrEqual(small.width, narrow.width)
        XCTAssertEqual(small.height, 204, accuracy: 0.001)
    }

    func testExpandedPanelWidthAdaptsToMeasuredNotch() {
        let builtIn = CGRect(x: 353, y: -832, width: 1280, height: 832)
        let measured = CGSize(width: 156, height: 28)
        let panel = NotchGeometry.panelRect(in: builtIn, expanded: true, notchSize: measured)
        XCTAssertEqual(panel.width, 300, accuracy: 0.001)
        XCTAssertEqual(panel.height, 232, accuracy: 0.001)
        XCTAssertEqual(panel.midX, builtIn.midX, accuracy: 0.001)
        XCTAssertEqual(panel.maxY, builtIn.maxY, accuracy: 0.001)
        XCTAssertEqual(NotchGeometry.expandedTopInset(for: measured), 28, accuracy: 0.001)
        XCTAssertEqual(NotchGeometry.expandedTopInset(for: nil), 0, accuracy: 0.001)
        let external = NotchGeometry.panelRect(in: builtIn, expanded: true, notchSize: nil)
        XCTAssertEqual(external.width, 360, accuracy: 0.001)
        XCTAssertEqual(external.height, 204, accuracy: 0.001)

        let widerNotch = NotchGeometry.panelRect(in: builtIn, expanded: true, notchSize: CGSize(width: 190, height: 32))
        XCTAssertEqual(widerNotch.width, 334, accuracy: 0.001)
        XCTAssertLessThanOrEqual(widerNotch.width, NotchGeometry.maxExpandedWidth)

        let hugeNotch = NotchGeometry.panelRect(in: builtIn, expanded: true, notchSize: CGSize(width: 400, height: 32))
        XCTAssertEqual(hugeNotch.width, NotchGeometry.maxExpandedWidth, accuracy: 0.001)

        let narrow = CGRect(x: 0, y: 0, width: 300, height: 500)
        let small = NotchGeometry.panelRect(in: narrow, expanded: true, notchSize: measured)
        XCTAssertLessThanOrEqual(small.width, narrow.width)
        XCTAssertGreaterThanOrEqual(small.minX, narrow.minX)
        XCTAssertLessThanOrEqual(small.maxX, narrow.maxX)
    }

    func testNotchedBodyStartsBelowMenuBar() {
        // Built-in display measured 2026-12-26: 156×28 pt cutout, 300 pt body.
        // The expanded panel adds the cutout height so its content sits below
        // the menu bar and never under the camera housing.
        let notch = CGSize(width: 156, height: 28)
        XCTAssertEqual(NotchGeometry.expandedTopInset(for: notch), 28, accuracy: 0.001)
        let bodyHeight = NotchGeometry.expandedHeight
        XCTAssertEqual(bodyHeight, 204, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(NotchGeometry.expandedWidth(for: notch, screenWidth: 1280), 300)
        XCTAssertEqual(NotchGeometry.expandedWidth(for: notch, screenWidth: 1280), 300, accuracy: 0.001)
    }

    func testCollapsedPillMatchesMeasuredNotch() {
        let notch = CGSize(width: 200, height: 32)
        let rect = NotchGeometry.collapsedPillRect(in: screen, notchSize: notch)
        XCTAssertEqual(rect.width, 200, accuracy: 0.001)
        XCTAssertEqual(rect.height, 32, accuracy: 0.001)
        XCTAssertEqual(rect.midX, screen.midX, accuracy: 0.001)
        XCTAssertEqual(rect.maxY, screen.maxY, accuracy: 0.001)
        XCTAssertTrue(screen.contains(rect))

        let fallback = NotchGeometry.collapsedPillRect(in: screen)
        XCTAssertEqual(fallback.width, NotchGeometry.fallbackPillWidth, accuracy: 0.001)
        XCTAssertEqual(fallback.height, NotchGeometry.fallbackPillHeight, accuracy: 0.001)
        XCTAssertEqual(fallback.midX, screen.midX, accuracy: 0.001)
        XCTAssertEqual(fallback.maxY, screen.maxY, accuracy: 0.001)

        // Oversized notch values are clamped to the screen.
        let tiny = CGRect(x: 0, y: 0, width: 120, height: 20)
        let clamped = NotchGeometry.collapsedPillRect(in: tiny, notchSize: CGSize(width: 300, height: 80))
        XCTAssertTrue(tiny.contains(clamped))
        XCTAssertEqual(clamped.width, 120, accuracy: 0.001)
        XCTAssertEqual(clamped.height, 20, accuracy: 0.001)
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

    func testTinyScreenClampingNeverExceedsScreen() {
        let tiny = CGRect(x: 10, y: 20, width: 200, height: 100)
        let expanded = NotchGeometry.panelRect(in: tiny, expanded: true)
        XCTAssertLessThanOrEqual(expanded.width, tiny.width)
        XCTAssertLessThanOrEqual(expanded.height, tiny.height)
        XCTAssertGreaterThanOrEqual(expanded.minX, tiny.minX)
        XCTAssertLessThanOrEqual(expanded.maxX, tiny.maxX)
        XCTAssertGreaterThanOrEqual(expanded.minY, tiny.minY)
        XCTAssertLessThanOrEqual(expanded.maxY, tiny.maxY)

        let collapsed = NotchGeometry.panelRect(in: tiny, expanded: false)
        XCTAssertLessThanOrEqual(collapsed.width, tiny.width)
        XCTAssertLessThanOrEqual(collapsed.height, tiny.height)
        XCTAssertGreaterThanOrEqual(collapsed.minX, tiny.minX)
        XCTAssertLessThanOrEqual(collapsed.maxX, tiny.maxX)
    }

    func testZoneTouchesPanelOnlyForTopCenter() {
        XCTAssertTrue(NotchGeometry.zoneTouchesPanel(for: .topCenter, in: screen))
        XCTAssertFalse(NotchGeometry.zoneTouchesPanel(for: .topLeft, in: screen))
        XCTAssertFalse(NotchGeometry.zoneTouchesPanel(for: .topRight, in: screen))
        XCTAssertFalse(NotchGeometry.zoneTouchesPanel(for: .bottomLeft, in: screen))
        XCTAssertFalse(NotchGeometry.zoneTouchesPanel(for: .bottomRight, in: screen))
        XCTAssertFalse(NotchGeometry.zoneTouchesPanel(for: .fourFingerSwipe, in: screen))
    }

    func testHoveredTriggerReturnsMatchingZone() {
        let point = CGPoint(x: screen.midX, y: screen.maxY - 2)
        XCTAssertEqual(NotchGeometry.hoveredTrigger(point: point, in: screen, triggers: [.topCenter]), .topCenter)
        XCTAssertNil(NotchGeometry.hoveredTrigger(point: point, in: screen, triggers: [.topLeft]))
        let corner = CGPoint(x: 2, y: 2)
        XCTAssertEqual(NotchGeometry.hoveredTrigger(point: corner, in: screen, triggers: [.topCenter, .bottomLeft]), .bottomLeft)
    }

    func testSwipeDetectorTriggersOnQuickVerticalFlick() {
        var detector = NotchSwipeDetector()
        XCTAssertFalse(detector.consume(deltaX: 0, deltaY: 10, phase: 1, momentumPhase: 0, isContinuous: true, timestamp: 1.0))
        XCTAssertFalse(detector.consume(deltaX: 0, deltaY: 50, phase: 2, momentumPhase: 0, isContinuous: true, timestamp: 1.05))
        XCTAssertTrue(detector.consume(deltaX: 0, deltaY: 70, phase: 2, momentumPhase: 0, isContinuous: true, timestamp: 1.10))
        // After firing, the detector resets and ignores trailing events.
        XCTAssertFalse(detector.consume(deltaX: 0, deltaY: 70, phase: 2, momentumPhase: 0, isContinuous: true, timestamp: 1.12))
    }

    func testSwipeDetectorRejectsSlowScrollMomentumAndHorizontal() {
        var slow = NotchSwipeDetector()
        XCTAssertFalse(slow.consume(deltaX: 0, deltaY: 30, phase: 1, momentumPhase: 0, isContinuous: true, timestamp: 1.0))
        XCTAssertFalse(slow.consume(deltaX: 0, deltaY: 60, phase: 2, momentumPhase: 0, isContinuous: true, timestamp: 1.5))
        XCTAssertFalse(slow.consume(deltaX: 0, deltaY: 60, phase: 2, momentumPhase: 0, isContinuous: true, timestamp: 1.55))

        var momentum = NotchSwipeDetector()
        XCTAssertFalse(momentum.consume(deltaX: 0, deltaY: 200, phase: 1, momentumPhase: 1, isContinuous: true, timestamp: 1.0))

        var mouseWheel = NotchSwipeDetector()
        XCTAssertFalse(mouseWheel.consume(deltaX: 0, deltaY: 200, phase: 1, momentumPhase: 0, isContinuous: false, timestamp: 1.0))

        var horizontal = NotchSwipeDetector()
        XCTAssertFalse(horizontal.consume(deltaX: 200, deltaY: 10, phase: 1, momentumPhase: 0, isContinuous: true, timestamp: 1.0))
        XCTAssertFalse(horizontal.consume(deltaX: 200, deltaY: 10, phase: 2, momentumPhase: 0, isContinuous: true, timestamp: 1.05))
    }

    func testSwipeDetectorCancelledPhaseNeverTriggers() {
        var detector = NotchSwipeDetector()
        XCTAssertFalse(detector.consume(deltaX: 0, deltaY: 200, phase: 8, momentumPhase: 0, isContinuous: true, timestamp: 1.0))
    }
}
