import Foundation

public struct PlannerItem: Codable, Equatable, Identifiable {
    public enum Kind: String, Codable, CaseIterable, Identifiable {
        case exam
        case test
        case coursework

        public var id: String { rawValue }
    }

    public enum Status: String, Codable, CaseIterable, Identifiable {
        case todo
        case doing
        case done

        public var id: String { rawValue }
    }

    public let id: UUID
    public var title: String
    public var course: String
    public var kind: Kind
    public var dueDate: Date
    public var status: Status

    public init(
        id: UUID = UUID(),
        title: String,
        course: String,
        kind: Kind,
        dueDate: Date,
        status: Status = .todo
    ) {
        self.id = id
        self.title = title
        self.course = course
        self.kind = kind
        self.dueDate = dueDate
        self.status = status
    }
}

public enum PlannerSchedule {
    /// Includes overdue and due-today items so unfinished work stays visible.
    public static func today(
        in items: [PlannerItem],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [PlannerItem] {
        let tomorrow = calendar.date(
            byAdding: .day,
            value: 1,
            to: calendar.startOfDay(for: now)
        )!
        return items
            .filter { $0.status != .done && $0.dueDate < tomorrow }
            .sorted { $0.dueDate < $1.dueDate }
    }

    /// Shows the next seven calendar days after today, without duplicating today's list.
    public static func thisWeek(
        in items: [PlannerItem],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [PlannerItem] {
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: 1, to: today)!
        let end = calendar.date(byAdding: .day, value: 8, to: today)!
        return items
            .filter { $0.status != .done && $0.dueDate >= start && $0.dueDate < end }
            .sorted { $0.dueDate < $1.dueDate }
    }
}
