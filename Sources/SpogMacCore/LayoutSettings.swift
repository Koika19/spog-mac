import Foundation

/// Layout presets for the sidebar position in the main window.
public enum LayoutPreset: String, Codable, CaseIterable {
    case defaultLayout = "default"
    case sidebarLeft = "sidebar-left"
    case sidebarRight = "sidebar-right"
    case sidebarBottom = "sidebar-bottom"

    public func displayName(for language: AppLanguage) -> String {
        let strings = PlannerStrings(language: language)
        switch self {
        case .defaultLayout: return strings.layoutDefault
        case .sidebarLeft: return strings.layoutSidebarLeft
        case .sidebarRight: return strings.layoutSidebarRight
        case .sidebarBottom: return strings.layoutSidebarBottom
        }
    }
}

/// Settings that control the main window layout.
public struct LayoutSettings: Codable, Equatable {
    public var sidebarPosition: LayoutPreset
    public var sidebarWidth: Int

    public init(
        sidebarPosition: LayoutPreset = .sidebarLeft,
        sidebarWidth: Int = 232
    ) {
        self.sidebarPosition = sidebarPosition
        self.sidebarWidth = sidebarWidth
    }

    public func clamped() -> LayoutSettings {
        LayoutSettings(
            sidebarPosition: sidebarPosition,
            sidebarWidth: min(max(sidebarWidth, 180), 400)
        )
    }

    private enum CodingKeys: String, CodingKey {
        case sidebarPosition, sidebarWidth
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            sidebarPosition: try container.decodeIfPresent(LayoutPreset.self, forKey: .sidebarPosition) ?? .sidebarLeft,
            sidebarWidth: try container.decodeIfPresent(Int.self, forKey: .sidebarWidth) ?? 232
        )
    }
}
