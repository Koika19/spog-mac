import Foundation
import CoreGraphics
import AppKit

/// Where a display sits in the global arrangement coordinate space.
public struct DisplayPlacement: Codable, Equatable, Hashable {
    public var displayID: UInt32
    public var originX: Int
    public var originY: Int
    public var name: String

    public init(displayID: UInt32, originX: Int, originY: Int, name: String = "") {
        self.displayID = displayID
        self.originX = originX
        self.originY = originY
        self.name = name
    }
}

/// A saved arrangement of displays (mirrored, laptop below, external on the left, etc.).
public struct DisplayPreset: Identifiable, Codable, Equatable {
    public let id: UUID
    public var name: String
    public var placements: [DisplayPlacement]
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        placements: [DisplayPlacement],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.placements = placements
        self.createdAt = createdAt
    }
}

public enum DisplayPresetError: Error, Equatable {
    case emptyName
    case emptyPlacements
    case duplicateName
    case notFound
}

/// Local library of saved display arrangements.
public struct DisplayPresetLibrary: Codable, Equatable {
    public private(set) var presets: [DisplayPreset]

    public init(presets: [DisplayPreset] = []) {
        self.presets = presets
    }

    @discardableResult
    public mutating func addPreset(
        name: String,
        placements: [DisplayPlacement],
        date: Date = Date()
    ) throws -> DisplayPreset {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw DisplayPresetError.emptyName }
        guard !placements.isEmpty else { throw DisplayPresetError.emptyPlacements }
        let isDuplicate = presets.contains {
            $0.name.localizedCaseInsensitiveCompare(trimmed) == .orderedSame
        }
        guard !isDuplicate else { throw DisplayPresetError.duplicateName }
        let preset = DisplayPreset(name: trimmed, placements: placements, createdAt: date)
        presets.append(preset)
        return preset
    }

    public mutating func rename(id: UUID, name: String) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw DisplayPresetError.emptyName }
        guard let index = presets.firstIndex(where: { $0.id == id }) else {
            throw DisplayPresetError.notFound
        }
        let isDuplicate = presets.contains {
            $0.id != id && $0.name.localizedCaseInsensitiveCompare(trimmed) == .orderedSame
        }
        guard !isDuplicate else { throw DisplayPresetError.duplicateName }
        presets[index].name = trimmed
    }

    public mutating func removePreset(id: UUID) {
        presets.removeAll { $0.id == id }
    }

    public mutating func updatePlacements(id: UUID, placements: [DisplayPlacement]) throws {
        guard let index = presets.firstIndex(where: { $0.id == id }) else {
            throw DisplayPresetError.notFound
        }
        guard !placements.isEmpty else { throw DisplayPresetError.emptyPlacements }
        presets[index].placements = placements
    }
}

public enum DisplayPresetStore {
    public static func load(from url: URL) -> DisplayPresetLibrary {
        guard let data = try? Data(contentsOf: url) else {
            return DisplayPresetLibrary()
        }
        return (try? JSONDecoder().decode(DisplayPresetLibrary.self, from: data)) ?? DisplayPresetLibrary()
    }

    public static func save(_ library: DisplayPresetLibrary, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(library)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}

/// Thin CoreGraphics bridge that reads and applies display arrangements.
public enum DisplayManager {
    /// Current active displays with their global origins.
    public static func currentPlacements() -> [DisplayPlacement] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }
        return ids.prefix(Int(count)).map { displayID in
            let bounds = CGDisplayBounds(displayID)
            let name = name(for: displayID)
            return DisplayPlacement(
                displayID: UInt32(displayID),
                originX: Int(bounds.origin.x.rounded()),
                originY: Int(bounds.origin.y.rounded()),
                name: name
            )
        }
    }

    /// Applies saved origins. Displays that are not currently connected are skipped.
    /// Returns how many displays were updated; throws on CoreGraphics failure.
    @discardableResult
    public static func apply(_ placements: [DisplayPlacement]) throws -> Int {
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let config else {
            throw DisplayApplyError.beginFailed
        }
        var applied = 0
        for placement in placements {
            let displayID = CGDirectDisplayID(placement.displayID)
            guard CGDisplayIsActive(displayID) != 0 else { continue }
            let result = CGConfigureDisplayOrigin(
                config,
                displayID,
                Int32(placement.originX),
                Int32(placement.originY)
            )
            if result == .success {
                applied += 1
            }
        }
        let complete = CGCompleteDisplayConfiguration(config, .forSession)
        guard complete == .success else {
            throw DisplayApplyError.completeFailed(complete.rawValue)
        }
        return applied
    }

    private static func name(for displayID: CGDirectDisplayID) -> String {
        let key = NSNumber(value: displayID)
        let screen = NSScreen.screens.first { screen in
            (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber) == key
        }
        return screen?.localizedName ?? "Display \(displayID)"
    }
}

public enum DisplayApplyError: Error, Equatable {
    case beginFailed
    case completeFailed(Int32)
}
