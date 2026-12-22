import Foundation

public enum Weekday: Int, Codable, CaseIterable {
    case monday = 1
    case tuesday
    case wednesday
    case thursday
    case friday
    case saturday
    case sunday

    public func displayTitle(for language: AppLanguage) -> String {
        let strings = PlannerStrings(language: language)
        switch self {
        case .monday: return strings.weekdayMonday
        case .tuesday: return strings.weekdayTuesday
        case .wednesday: return strings.weekdayWednesday
        case .thursday: return strings.weekdayThursday
        case .friday: return strings.weekdayFriday
        case .saturday: return strings.weekdaySaturday
        case .sunday: return strings.weekdaySunday
        }
    }

    /// Converts `Calendar.component(.weekday)` (Sunday = 1) to a Monday-first weekday.
    public init(calendarWeekday: Int) {
        switch calendarWeekday {
        case 1: self = .sunday
        case 2: self = .monday
        case 3: self = .tuesday
        case 4: self = .wednesday
        case 5: self = .thursday
        case 6: self = .friday
        default: self = .saturday
        }
    }

    public static func today(calendar: Calendar = .current, date: Date = Date()) -> Weekday {
        Weekday(calendarWeekday: calendar.component(.weekday, from: date))
    }

    public static let mondayFirstOrder: [Weekday] = [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday]
}

/// A regular weekly class (pair) in the timetable.
public struct ClassMeeting: Identifiable, Codable, Equatable {
    public let id: UUID
    public var course: String
    public var room: String
    public var weekday: Weekday
    public var startMinutes: Int
    public var endMinutes: Int
    public var note: String

    public init(
        id: UUID = UUID(),
        course: String,
        room: String = "",
        weekday: Weekday,
        startMinutes: Int,
        endMinutes: Int,
        note: String = ""
    ) {
        self.id = id
        self.course = course.trimmingCharacters(in: .whitespacesAndNewlines)
        self.room = room.trimmingCharacters(in: .whitespacesAndNewlines)
        self.weekday = weekday
        self.startMinutes = startMinutes
        self.endMinutes = endMinutes
        self.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

public enum ScheduleError: Error, Equatable {
    case emptyCourse
    case invalidTime
    case duplicate
    case notFound
}

public struct ClassSchedule: Codable, Equatable {
    public private(set) var meetings: [ClassMeeting]

    public init(meetings: [ClassMeeting] = []) {
        self.meetings = meetings.sorted(by: Self.sortByTime)
    }

    private static func sortByTime(_ lhs: ClassMeeting, _ rhs: ClassMeeting) -> Bool {
        if lhs.weekday.rawValue != rhs.weekday.rawValue {
            return lhs.weekday.rawValue < rhs.weekday.rawValue
        }
        if lhs.startMinutes != rhs.startMinutes {
            return lhs.startMinutes < rhs.startMinutes
        }
        return lhs.course.localizedCaseInsensitiveCompare(rhs.course) == .orderedAscending
    }

    private func validate(_ meeting: ClassMeeting, ignoringID: UUID? = nil) throws -> ClassMeeting {
        let course = meeting.course.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !course.isEmpty else { throw ScheduleError.emptyCourse }
        guard meeting.startMinutes >= 0, meeting.endMinutes <= 24 * 60, meeting.startMinutes < meeting.endMinutes else {
            throw ScheduleError.invalidTime
        }
        let normalized = ClassMeeting(
            id: meeting.id,
            course: course,
            room: meeting.room,
            weekday: meeting.weekday,
            startMinutes: meeting.startMinutes,
            endMinutes: meeting.endMinutes,
            note: meeting.note
        )
        let isDuplicate = meetings.contains { existing in
            existing.id != ignoringID &&
            existing.course == normalized.course &&
            existing.weekday == normalized.weekday &&
            existing.startMinutes == normalized.startMinutes &&
            existing.endMinutes == normalized.endMinutes
        }
        guard !isDuplicate else { throw ScheduleError.duplicate }
        return normalized
    }

    public mutating func addValidated(_ meeting: ClassMeeting) throws {
        let normalized = try validate(meeting)
        meetings.append(normalized)
        meetings.sort(by: Self.sortByTime)
    }

    public mutating func updateValidated(_ meeting: ClassMeeting) throws {
        guard let index = meetings.firstIndex(where: { $0.id == meeting.id }) else {
            throw ScheduleError.notFound
        }
        let normalized = try validate(meeting, ignoringID: meeting.id)
        meetings[index] = normalized
        meetings.sort(by: Self.sortByTime)
    }

    @discardableResult
    public mutating func remove(id: UUID) -> Bool {
        guard let index = meetings.firstIndex(where: { $0.id == id }) else { return false }
        meetings.remove(at: index)
        return true
    }

    public func meetings(for weekday: Weekday) -> [ClassMeeting] {
        meetings.filter { $0.weekday == weekday }
    }

    public func meetings(on date: Date, calendar: Calendar = .current) -> [ClassMeeting] {
        meetings(for: Weekday.today(calendar: calendar, date: date))
    }
}

public enum ScheduleStore {
    public static func load(from url: URL) -> ClassSchedule {
        guard let data = try? Data(contentsOf: url) else {
            return ClassSchedule()
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(ClassSchedule.self, from: data)) ?? ClassSchedule()
    }

    public static func save(_ schedule: ClassSchedule, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(schedule)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
