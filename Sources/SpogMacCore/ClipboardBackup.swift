import Foundation

public struct ClipboardBackup: Codable, Equatable {
    public static let currentVersion = 1

    public var version: Int
    public var exportedAt: Date
    public var history: ClipboardHistory
    public var collection: ClipboardCollection

    public init(
        version: Int = ClipboardBackup.currentVersion,
        exportedAt: Date = Date(),
        history: ClipboardHistory,
        collection: ClipboardCollection = ClipboardCollection()
    ) {
        self.version = version
        self.exportedAt = exportedAt
        self.history = history
        self.collection = collection
    }
}

public enum ClipboardBackupError: Error, Equatable {
    case unsupportedVersion(Int)
    case fileTooLarge
}

public enum ClipboardBackupStore {
    public static func data(for backup: ClipboardBackup) throws -> Data {
        try ClipboardJSON.encode(backup)
    }

    public static func backup(from data: Data) throws -> ClipboardBackup {
        let backup = try ClipboardJSON.decode(ClipboardBackup.self, from: data)
        guard backup.version == ClipboardBackup.currentVersion else {
            throw ClipboardBackupError.unsupportedVersion(backup.version)
        }
        return backup
    }

    public static func write(_ backup: ClipboardBackup, to url: URL) throws {
        try ClipboardJSON.write(data(for: backup), to: url)
    }

    public static func read(from url: URL) throws -> ClipboardBackup {
        try backup(from: ClipboardJSON.read(from: url))
    }
}
