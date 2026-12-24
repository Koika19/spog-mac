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
        case (.topCenter, .ru): return "Зона у верхнего края по центру экрана"
        case (.topCenter, .en): return "Zone at the top edge in the centre of the screen"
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
    public static let expandedHeight: CGFloat = 268
    public static let collapsedHeight: CGFloat = 30
    public static let maxExpandedWidth: CGFloat = 480

    /// Hover zone for a pointer-driven trigger, or nil for gesture triggers.
    public static func hoverRect(for trigger: NotchTrigger, in screen: CGRect) -> CGRect? {
        guard screen.width > 0, screen.height > 0 else { return nil }
        switch trigger {
        case .topCenter:
            let width = min(300, max(80, screen.width * 0.36))
            let height: CGFloat = 9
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

    /// True when the pointer is inside any enabled hover trigger zone on the given screen.
    public static func isHovered(point: CGPoint, in screen: CGRect, triggers: [NotchTrigger]) -> Bool {
        triggers.contains { trigger in
            guard let rect = hoverRect(for: trigger, in: screen) else { return false }
            return rect.contains(point)
        }
    }

    /// Panel frame attached to the top edge of the screen, horizontally centred.
    public static func panelRect(in screen: CGRect, expanded: Bool) -> CGRect {
        let width: CGFloat
        let height: CGFloat
        if expanded {
            width = min(maxExpandedWidth, max(280, screen.width - 32))
            height = min(expandedHeight, max(180, screen.height - 40))
        } else {
            width = min(220, max(120, screen.width - 20))
            height = collapsedHeight
        }
        let x = screen.midX - width / 2
        let y = screen.maxY - height
        return CGRect(x: x, y: y, width: width, height: height)
    }
}
