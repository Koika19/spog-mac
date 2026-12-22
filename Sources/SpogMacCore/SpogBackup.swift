import Foundation

/// Portable snapshot of the planner and timetable.
/// Both the Mac and iOS apps use this format so a file can move between devices.
public struct SpogBackup: Codable, Equatable {
    public static let currentVersion = 1

    public var version: Int
    public var exportedAt: Date
    public var planner: SemesterPlanner
    public var schedule: ClassSchedule

    public init(
        version: Int = SpogBackup.currentVersion,
        exportedAt: Date = Date(),
        planner: SemesterPlanner,
        schedule: ClassSchedule = ClassSchedule()
    ) {
        self.version = version
        self.exportedAt = exportedAt
        self.planner = planner
        self.schedule = schedule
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
