import Foundation

/// One completed focus (work) interval.
public struct FocusRecord: Identifiable, Codable, Equatable {
    public let id: UUID
    public let completedAt: Date
    public let minutes: Int
    public let taskTitle: String?
    public let course: String?

    public init(
        id: UUID = UUID(),
        completedAt: Date = Date(),
        minutes: Int,
        taskTitle: String? = nil,
        course: String? = nil
    ) {
        self.id = id
        self.completedAt = completedAt
        self.minutes = max(minutes, 1)
        self.taskTitle = taskTitle
        self.course = course
    }

    private enum CodingKeys: String, CodingKey {
        case id, completedAt, minutes, taskTitle, course
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.completedAt = try container.decodeIfPresent(Date.self, forKey: .completedAt) ?? Date()
        self.minutes = max(try container.decodeIfPresent(Int.self, forKey: .minutes) ?? 1, 1)
        self.taskTitle = try container.decodeIfPresent(String.self, forKey: .taskTitle)
        self.course = try container.decodeIfPresent(String.self, forKey: .course)
    }
}

public struct FocusDayTotal: Identifiable, Equatable {
    public let date: Date
    public let minutes: Int
    public let sessions: Int

    public var id: Date { date }

    public init(date: Date, minutes: Int, sessions: Int) {
        self.date = date
        self.minutes = minutes
        self.sessions = sessions
    }
}

/// Local focus history used for the streak and the weekly chart.
public struct FocusHistory: Codable, Equatable {
    public private(set) var records: [FocusRecord]
    public static let maxRecords = 500

    public init(records: [FocusRecord] = []) {
        self.records = FocusHistory.sorted(records)
        if self.records.count > FocusHistory.maxRecords {
            self.records = Array(self.records.prefix(FocusHistory.maxRecords))
        }
    }

    private enum CodingKeys: String, CodingKey {
        case records
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decoded = try container.decodeIfPresent([FocusRecord].self, forKey: .records) ?? []
        self.init(records: decoded)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(records, forKey: .records)
    }

    private static func sorted(_ records: [FocusRecord]) -> [FocusRecord] {
        records.sorted { lhs, rhs in
            if lhs.completedAt != rhs.completedAt { return lhs.completedAt > rhs.completedAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    public mutating func add(_ record: FocusRecord) {
        records.append(record)
        records = FocusHistory.sorted(records)
        if records.count > FocusHistory.maxRecords {
            records = Array(records.prefix(FocusHistory.maxRecords))
        }
    }

    /// Union with another history; records are deduplicated by id.
    public func merged(with other: FocusHistory) -> FocusHistory {
        var byID: [UUID: FocusRecord] = [:]
        for record in records { byID[record.id] = record }
        for record in other.records where byID[record.id] == nil {
            byID[record.id] = record
        }
        return FocusHistory(records: Array(byID.values))
    }

    public var totalSessions: Int { records.count }

    public var totalMinutes: Int {
        records.reduce(0) { $0 + $1.minutes }
    }

    public func minutes(on day: Date, calendar: Calendar = .current) -> Int {
        records
            .filter { calendar.isDate($0.completedAt, inSameDayAs: day) }
            .reduce(0) { $0 + $1.minutes }
    }

    public func sessions(on day: Date, calendar: Calendar = .current) -> Int {
        records.filter { calendar.isDate($0.completedAt, inSameDayAs: day) }.count
    }

    /// Chronological totals for the last `count` days, ending with `date`'s day.
    public func lastDays(
        _ count: Int,
        endingAt date: Date = Date(),
        calendar: Calendar = .current
    ) -> [FocusDayTotal] {
        guard count > 0 else { return [] }
        let today = calendar.startOfDay(for: date)
        var totals: [FocusDayTotal] = []
        for offset in stride(from: count - 1, through: 0, by: -1) {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let dayRecords = records.filter { calendar.isDate($0.completedAt, inSameDayAs: day) }
            totals.append(
                FocusDayTotal(
                    date: day,
                    minutes: dayRecords.reduce(0) { $0 + $1.minutes },
                    sessions: dayRecords.count
                )
            )
        }
        return totals
    }

    public func minutesInLastWeek(asOf date: Date = Date(), calendar: Calendar = .current) -> Int {
        lastDays(7, endingAt: date, calendar: calendar).reduce(0) { $0 + $1.minutes }
    }

    /// Consecutive days with at least one completed focus session.
    /// Today without sessions does not break the streak until the day is over.
    public func currentStreak(asOf date: Date = Date(), calendar: Calendar = .current) -> Int {
        let days = Set(records.map { calendar.startOfDay(for: $0.completedAt) })
        guard !days.isEmpty else { return 0 }
        let today = calendar.startOfDay(for: date)
        var cursor: Date
        if days.contains(today) {
            cursor = today
        } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: today), days.contains(yesterday) {
            cursor = yesterday
        } else {
            return 0
        }
        var streak = 0
        while days.contains(cursor) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return streak
    }
}

public enum FocusHistoryStore {
    public static func load(from url: URL) -> FocusHistory {
        guard let data = try? Data(contentsOf: url) else {
            return FocusHistory()
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(FocusHistory.self, from: data)) ?? FocusHistory()
    }

    public static func save(_ history: FocusHistory, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(history)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
