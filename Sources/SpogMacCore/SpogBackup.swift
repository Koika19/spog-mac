import Foundation

/// Portable snapshot of the planner, timetable and notes.
/// Both the Mac and iOS apps use this format so a file can move between devices.
/// Version 2 adds `notes`; version 1 files (planner + schedule) still import,
/// their notes come back as an empty collection.
public struct SpogBackup: Codable, Equatable {
    public static let currentVersion = 2

    public var version: Int
    public var exportedAt: Date
    public var planner: SemesterPlanner
    public var schedule: ClassSchedule
    public var notes: NotesCollection

    public init(
        version: Int = SpogBackup.currentVersion,
        exportedAt: Date = Date(),
        planner: SemesterPlanner,
        schedule: ClassSchedule = ClassSchedule(),
        notes: NotesCollection = NotesCollection()
    ) {
        self.version = version
        self.exportedAt = exportedAt
        self.planner = planner
        self.schedule = schedule
        self.notes = notes
    }

    private enum CodingKeys: String, CodingKey {
        case version, exportedAt, planner, schedule, notes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decode(Int.self, forKey: .version)
        exportedAt = try container.decode(Date.self, forKey: .exportedAt)
        planner = try container.decode(SemesterPlanner.self, forKey: .planner)
        schedule = try container.decodeIfPresent(ClassSchedule.self, forKey: .schedule) ?? ClassSchedule()
        notes = try container.decodeIfPresent(NotesCollection.self, forKey: .notes) ?? NotesCollection()
    }
}

public enum SpogBackupError: Error, Equatable {
    case unsupportedVersion(Int)
}

public enum SpogBackupStore {
    public static func data(for backup: SpogBackup) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(backup)
    }

    public static func backup(from data: Data) throws -> SpogBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup = try decoder.decode(SpogBackup.self, from: data)
        guard backup.version <= SpogBackup.currentVersion else {
            throw SpogBackupError.unsupportedVersion(backup.version)
        }
        return backup
    }

    public static func write(_ backup: SpogBackup, to url: URL) throws {
        let data = try data(for: backup)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    public static func read(from url: URL) throws -> SpogBackup {
        try backup(from: Data(contentsOf: url))
    }

    public static func suggestedFileName(date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return "spog-planner-\(formatter.string(from: date)).json"
    }
}
