import Foundation

/// Cards on the Home dashboard that can be reordered or hidden by the user.
public enum HomePanel: String, Codable, CaseIterable {
    case stats
    case deadlines
    case todayPlan
    case quote
    case quickNote
    case plannerCard
    case focusCard
    case notesCard
    case materialsCard
    case studyOverview

    public static let defaultOrder: [HomePanel] = [
        .stats,
        .deadlines,
        .todayPlan,
        .quote,
        .quickNote,
        .plannerCard,
        .focusCard,
        .notesCard,
        .materialsCard,
        .studyOverview,
    ]

    /// Relative width on a three-column row. Panels with weight 3 take a full row.
    public var widthWeight: Int {
        switch self {
        case .stats, .deadlines, .studyOverview:
            return 3
        case .todayPlan:
            return 2
        case .quote, .quickNote, .plannerCard, .focusCard, .notesCard, .materialsCard:
            return 1
        }
    }

    public func title(for language: AppLanguage) -> String {
        switch self {
        case .stats:
            return language == .ru ? "Статистика" : "Stats"
        case .deadlines:
            return language == .ru ? "Скорые дедлайны" : "Upcoming deadlines"
        case .todayPlan:
            return language == .ru ? "План на сегодня" : "Today’s plan"
        case .quote:
            return language == .ru ? "Цитата дня" : "Daily quote"
        case .quickNote:
            return language == .ru ? "Быстрая заметка" : "Quick note"
        case .plannerCard:
            return language == .ru ? "Карточка планера" : "Planner card"
        case .focusCard:
            return language == .ru ? "Карточка фокуса" : "Focus card"
        case .notesCard:
            return language == .ru ? "Карточка заметок" : "Notes card"
        case .materialsCard:
            return language == .ru ? "Карточка материалов" : "Materials card"
        case .studyOverview:
            return language == .ru ? "Обзор учёбы" : "Study overview"
        }
    }

    public var iconName: String {
        switch self {
        case .stats: return "chart.bar.fill"
        case .deadlines: return "exclamationmark.triangle.fill"
        case .todayPlan: return "sun.max.fill"
        case .quote: return "quote.opening"
        case .quickNote: return "square.and.pencil"
        case .plannerCard: return "graduationcap.fill"
        case .focusCard: return "timer"
        case .notesCard: return "note.text"
        case .materialsCard: return "folder.fill"
        case .studyOverview: return "chart.bar.doc.horizontal"
        }
    }
}

public extension HomePanel {
    /// Groups panels into visual rows: full-width panels get their own row,
    /// compact ones share a row up to three weight units.
    static func groupedRows(_ panels: [HomePanel]) -> [[HomePanel]] {
        var rows: [[HomePanel]] = []
        var current: [HomePanel] = []
        var weight = 0
        for panel in panels {
            let panelWeight = panel.widthWeight
            if panelWeight >= 3 {
                if !current.isEmpty {
                    rows.append(current)
                    current = []
                    weight = 0
                }
                rows.append([panel])
            } else if weight + panelWeight > 3 {
                if !current.isEmpty { rows.append(current) }
                current = [panel]
                weight = panelWeight
            } else {
                current.append(panel)
                weight += panelWeight
            }
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }
}

/// Order and visibility of the Home dashboard panels, stored in settings.json.
public struct HomeLayoutSettings: Codable, Equatable {
    public var order: [HomePanel]
    public var hidden: Set<HomePanel>

    public init(order: [HomePanel] = HomePanel.defaultOrder, hidden: Set<HomePanel> = []) {
        self.order = HomeLayoutSettings.normalized(order)
        self.hidden = hidden
    }

    /// Keeps every known panel exactly once, appending missing ones in default order.
    public static func normalized(_ order: [HomePanel]) -> [HomePanel] {
        var seen = Set<HomePanel>()
        var result: [HomePanel] = []
        for panel in order where !seen.contains(panel) {
            seen.insert(panel)
            result.append(panel)
        }
        for panel in HomePanel.defaultOrder where !seen.contains(panel) {
            result.append(panel)
        }
        return result
    }

    private enum CodingKeys: String, CodingKey {
        case order, hidden
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawOrder = try container.decodeIfPresent([String].self, forKey: .order) ?? []
        let rawHidden = try container.decodeIfPresent([String].self, forKey: .hidden) ?? []
        let order = rawOrder.compactMap(HomePanel.init(rawValue:))
        let hidden = Set(rawHidden.compactMap(HomePanel.init(rawValue:)))
        self.init(order: order.isEmpty ? HomePanel.defaultOrder : order, hidden: hidden)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(order.map(\.rawValue), forKey: .order)
        try container.encode(hidden.map(\.rawValue).sorted(), forKey: .hidden)
    }

    public var visiblePanels: [HomePanel] {
        order.filter { !hidden.contains($0) }
    }

    public var isDefault: Bool {
        order == HomePanel.defaultOrder && hidden.isEmpty
    }

    public mutating func setHidden(_ panel: HomePanel, _ isHidden: Bool) {
        if isHidden {
            hidden.insert(panel)
        } else {
            hidden.remove(panel)
        }
    }

    public mutating func toggleHidden(_ panel: HomePanel) {
        setHidden(panel, !hidden.contains(panel))
    }

    /// Moves a panel into the slot currently occupied by `target`.
    /// The panel takes the target's original index in both drag directions.
    public mutating func move(_ panel: HomePanel, over target: HomePanel) {
        guard panel != target,
              let from = order.firstIndex(of: panel),
              let to = order.firstIndex(of: target) else { return }
        order.remove(at: from)
        order.insert(panel, at: min(to, order.count))
    }

    /// True when moving `panel` over `target` would change the order.
    public func canMove(_ panel: HomePanel, over target: HomePanel) -> Bool {
        guard panel != target,
              let from = order.firstIndex(of: panel),
              let to = order.firstIndex(of: target) else { return false }
        return from != to
    }

    public mutating func moveUp(_ panel: HomePanel) {
        guard let index = order.firstIndex(of: panel), index > 0 else { return }
        order.swapAt(index, index - 1)
    }

    public mutating func moveDown(_ panel: HomePanel) {
        guard let index = order.firstIndex(of: panel), index < order.count - 1 else { return }
        order.swapAt(index, index + 1)
    }

    public mutating func reset() {
        order = HomePanel.defaultOrder
        hidden = []
    }
}
