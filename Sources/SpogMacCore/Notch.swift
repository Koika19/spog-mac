import Foundation
import CoreGraphics

/// Ways to open the notch-style quick panel.
public enum NotchTrigger: String, Codable, CaseIterable, Identifiable {
    /// Hover over the top-centre edge of the screen (where the notch is on newer MacBooks).
    case topCenter
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight
    /// Experimental trackpad swipe gesture (requires Accessibility permission to observe global input).
    case fourFingerSwipe

    public var id: String { rawValue }

    /// True for triggers driven by the pointer position.
    public var isHover: Bool { self != .fourFingerSwipe }

    /// True for triggers that need global input observation.
    public var needsAccessibility: Bool { self == .fourFingerSwipe }

    public func displayTitle(for language: AppLanguage) -> String {
        switch (self, language) {
        case (.topCenter, .ru): return "Наведение на верхнюю середину"
        case (.topCenter, .en): return "Hover over top centre"
        case (.topLeft, .ru): return "Левый верхний угол"
        case (.topLeft, .en): return "Top-left corner"
        case (.topRight, .ru): return "Правый верхний угол"
        case (.topRight, .en): return "Top-right corner"
        case (.bottomLeft, .ru): return "Левый нижний угол"
        case (.bottomLeft, .en): return "Bottom-left corner"
        case (.bottomRight, .ru): return "Правый нижний угол"
        case (.bottomRight, .en): return "Bottom-right corner"
        case (.fourFingerSwipe, .ru): return "Свайп по тачпаду"
        case (.fourFingerSwipe, .en): return "Trackpad swipe"
        }
    }

    public func details(for language: AppLanguage) -> String {
        switch (self, language) {
        case (.topCenter, .ru): return "Верхняя полоса по центру экрана — область выреза или меню-бара"
        case (.topCenter, .en): return "Top band in the centre of the screen — the notch or menu-bar area"
        case (.topLeft, .ru): return "Зона у верхнего левого угла"
        case (.topLeft, .en): return "Zone at the top-left corner of the screen"
        case (.topRight, .ru): return "Зона у верхнего правого угла"
        case (.topRight, .en): return "Zone at the top-right corner of the screen"
        case (.bottomLeft, .ru): return "Зона у нижнего левого угла"
        case (.bottomLeft, .en): return "Zone at the bottom-left corner of the screen"
        case (.bottomRight, .ru): return "Зона у нижнего правого угла"
        case (.bottomRight, .en): return "Zone at the bottom-right corner of the screen"
        case (.fourFingerSwipe, .ru): return "Резкий свайп по тачпаду; нужен доступ «Универсальный доступ»"
        case (.fourFingerSwipe, .en): return "A quick trackpad swipe; requires Accessibility access"
        }
    }
}

/// Preferences for the notch-style quick panel.
public struct NotchSettings: Codable, Equatable {
    public var isEnabled: Bool
    /// Active triggers. Can be empty when the feature is enabled but no trigger is chosen.
    public var triggers: [NotchTrigger]

    public init(isEnabled: Bool = true, triggers: [NotchTrigger] = [.topCenter]) {
        self.isEnabled = isEnabled
        self.triggers = Self.normalized(triggers)
    }

    public func isTriggerEnabled(_ trigger: NotchTrigger) -> Bool {
        triggers.contains(trigger)
    }

    public mutating func setTrigger(_ trigger: NotchTrigger, enabled: Bool) {
        var set = Set(triggers)
        if enabled {
            set.insert(trigger)
        } else {
            set.remove(trigger)
        }
        triggers = Self.normalized(Array(set))
    }

    /// True when at least one pointer-driven trigger is active.
    public var hasHoverTrigger: Bool {
        triggers.contains { $0.isHover }
    }

    private static func normalized(_ triggers: [NotchTrigger]) -> [NotchTrigger] {
        let set = Set(triggers)
        return NotchTrigger.allCases.filter { set.contains($0) }
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, triggers
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let enabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        let rawTriggers: [String]?
        if let strings = try? container.decodeIfPresent([String].self, forKey: .triggers) {
            rawTriggers = strings
        } else if let typed = try? container.decodeIfPresent([NotchTrigger].self, forKey: .triggers) {
            rawTriggers = typed.map(\.rawValue)
        } else {
            rawTriggers = nil
        }
        let triggers: [NotchTrigger]
        if let rawTriggers {
            triggers = rawTriggers.compactMap(NotchTrigger.init(rawValue:))
        } else {
            triggers = [.topCenter]
        }
        self.init(isEnabled: enabled, triggers: triggers)
    }
}

/// Geometry helpers for the notch panel and its hover zones.
/// All rectangles use Cocoa screen coordinates (origin at the bottom-left, Y grows upwards).
public enum NotchGeometry {
    public static let expandedHeight: CGFloat = 204
    public static let collapsedHeight: CGFloat = 30
    public static let minExpandedWidth: CGFloat = 280
    public static let maxExpandedWidth: CGFloat = 360
    /// Fallback collapsed pill for screens without a hardware notch.
    public static let fallbackPillWidth: CGFloat = 190
    public static let fallbackPillHeight: CGFloat = 26

    /// Hover zone for a pointer-driven trigger, or nil for gesture triggers.
    public static func hoverRect(for trigger: NotchTrigger, in screen: CGRect) -> CGRect? {
        guard screen.width > 0, screen.height > 0 else { return nil }
        switch trigger {
        case .topCenter:
            // Cover the whole menu-bar / notch band, not just the last few
            // pixels: on notched Macs the pointer cannot reliably reach the
            // very top edge above the camera housing, so a 9 pt strip never
            // fired even though corner zones did.
            let width = min(300, max(80, screen.width * 0.36))
            let height = min(40, max(9, screen.height))
            return CGRect(x: screen.midX - width / 2, y: screen.maxY - height, width: width, height: height)
        case .topLeft:
            let width = min(140, max(60, screen.width * 0.12))
            let height: CGFloat = 9
            return CGRect(x: screen.minX, y: screen.maxY - height, width: width, height: height)
        case .topRight:
            let width = min(140, max(60, screen.width * 0.12))
            let height: CGFloat = 9
            return CGRect(x: screen.maxX - width, y: screen.maxY - height, width: width, height: height)
        case .bottomLeft:
            let side = cornerSide(for: screen)
            return CGRect(x: screen.minX, y: screen.minY, width: side, height: side)
        case .bottomRight:
            let side = cornerSide(for: screen)
            return CGRect(x: screen.maxX - side, y: screen.minY, width: side, height: side)
        case .fourFingerSwipe:
            return nil
        }
    }

    private static func cornerSide(for screen: CGRect) -> CGFloat {
        min(60, max(34, min(screen.width, screen.height) * 0.07))
    }

    /// Returns the first enabled hover trigger whose zone contains the pointer.
    public static func hoveredTrigger(point: CGPoint, in screen: CGRect, triggers: [NotchTrigger]) -> NotchTrigger? {
        triggers.first { trigger in
            guard let rect = hoverRect(for: trigger, in: screen) else { return false }
            return rect.contains(point)
        }
    }

    /// True when the pointer is inside any enabled hover trigger zone on the given screen.
    public static func isHovered(point: CGPoint, in screen: CGRect, triggers: [NotchTrigger]) -> Bool {
        hoveredTrigger(point: point, in: screen, triggers: triggers) != nil
    }

    /// Expanded panel width for a measured hardware notch. A wider cutout gets a
    /// proportionally wider panel, while narrow cutouts keep the panel close to
    /// the notch so it does not cover the menu-bar items on either side.
    public static func expandedWidth(for notchSize: CGSize?, screenWidth: CGFloat) -> CGFloat {
        let safeWidth = max(screenWidth, 1)
        let target: CGFloat
        if let notchSize, notchSize.width > 40 {
            target = max(notchSize.width + 144, minExpandedWidth)
        } else {
            target = maxExpandedWidth
        }
        let capped = min(target, maxExpandedWidth)
        let available = max(minExpandedWidth, safeWidth - 32)
        return min(capped, available, safeWidth)
    }

    /// Height of the transparent/notch-only strip above the expanded panel body
    /// on notched Macs. The body starts below the menu bar so menu items left
    /// and right of the cutout are not covered while the panel is open.
    public static func expandedTopInset(for notchSize: CGSize?) -> CGFloat {
        guard let notchSize, notchSize.height > 0 else { return 0 }
        return notchSize.height
    }

    /// Panel frame attached to the top edge of the screen, horizontally centred.
    /// Never extends past the screen edges, even on tiny or odd displays.
    /// Pass the measured notch size on notched Macs so the expanded panel fits
    /// the hardware cutout instead of covering the whole centre of the menu bar.
    public static func panelRect(in screen: CGRect, expanded: Bool, notchSize: CGSize? = nil) -> CGRect {
        let safeWidth = max(screen.width, 1)
        let safeHeight = max(screen.height, 1)
        let width: CGFloat
        let height: CGFloat
        if expanded {
            width = expandedWidth(for: notchSize, screenWidth: safeWidth)
            let inset = expandedTopInset(for: notchSize)
            height = min(expandedHeight + inset, max(180, safeHeight - 40), safeHeight)
        } else {
            width = min(220, max(120, safeWidth - 20), safeWidth)
            height = min(collapsedHeight, safeHeight)
        }
        let x = screen.midX - width / 2
        let y = screen.maxY - height
        return CGRect(x: x, y: y, width: width, height: height)
    }

    /// Frame of the collapsed pill attached to the top edge and centred.
    /// On notched Macs pass the measured notch size so the pill sits exactly
    /// behind the hardware notch and blends with it; otherwise a small pill
    /// is returned. The result never exceeds the screen.
    public static func collapsedPillRect(in screen: CGRect, notchSize: CGSize? = nil) -> CGRect {
        let safeWidth = max(screen.width, 1)
        let safeHeight = max(screen.height, 1)
        let rawWidth = notchSize?.width ?? fallbackPillWidth
        let rawHeight = notchSize?.height ?? fallbackPillHeight
        let width = min(max(rawWidth, 1), safeWidth)
        let height = min(max(rawHeight, 1), safeHeight)
        let x = screen.midX - width / 2
        let y = screen.maxY - height
        return CGRect(x: x, y: y, width: width, height: height)
    }

    /// True when the expanded panel overlaps the given hover zone, so the pointer
    /// can travel from the trigger straight into the panel.
    public static func zoneTouchesPanel(for trigger: NotchTrigger, in screen: CGRect) -> Bool {
        guard let zone = hoverRect(for: trigger, in: screen) else { return false }
        let panel = panelRect(in: screen, expanded: true)
        return zone.intersects(panel)
    }
}

/// Detects a quick trackpad flick from scroll-wheel events. macOS does not expose
/// the finger count for scroll events, so this is a fast vertical flick heuristic
/// (short time window, large dominant delta, no momentum phase).
public struct NotchSwipeDetector: Equatable {
    public var threshold: CGFloat
    public var maxDuration: TimeInterval
    public var maxEvents: Int

    private var active = false
    private var startedAt: TimeInterval = 0
    private var elapsed: TimeInterval = 0
    private var vertical: CGFloat = 0
    private var horizontal: CGFloat = 0
    private var eventCount = 0

    public init(threshold: CGFloat = 120, maxDuration: TimeInterval = 0.24, maxEvents: Int = 8) {
        self.threshold = threshold
        self.maxDuration = maxDuration
        self.maxEvents = maxEvents
    }

    /// Feeds one scroll event. Returns true exactly when a quick flick completes.
    public mutating func consume(
        deltaX: CGFloat,
        deltaY: CGFloat,
        phase: Int64,
        momentumPhase: Int64,
        isContinuous: Bool,
        timestamp: TimeInterval
    ) -> Bool {
        // Mouse wheels and inertial scrolling never trigger the notch.
        guard isContinuous, momentumPhase == 0 else {
            reset()
            return false
        }
        if phase == 1 { // began
            active = true
            startedAt = timestamp
            elapsed = 0
            vertical = 0
            horizontal = 0
            eventCount = 0
        }
        guard active else { return false }
        let age = timestamp - startedAt
        if age > maxDuration || age < -0.05 {
            reset()
            return false
        }
        elapsed = max(age, 0)
        vertical += deltaY
        horizontal += deltaX
        eventCount += 1
        let finished = phase == 4 || phase == 8 // ended / cancelled
        let dominant = abs(vertical) >= abs(horizontal) * 2.5
        let quick = elapsed <= maxDuration && eventCount <= maxEvents
        let enough = abs(vertical) >= threshold
        let triggered = enough && dominant && quick && phase != 8
        if triggered || finished || eventCount > maxEvents {
            reset()
        }
        return triggered
    }

    public mutating func reset() {
        active = false
        vertical = 0
        horizontal = 0
        eventCount = 0
        elapsed = 0
    }
}
