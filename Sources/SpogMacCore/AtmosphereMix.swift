import Foundation

/// One audio layer in an atmosphere mix: a built-in generator or a local user file.
public struct AtmosphereLayer: Codable, Equatable, Identifiable {
    public var id: UUID
    /// Built-in sound generator. Nil for local user files.
    public var kind: SoundKind?
    /// Display name for a local user file (never a full path).
    public var localName: String?
    /// Security-scoped bookmark for a local user file.
    public var bookmark: Data?
    /// Per-layer volume from 0 to 1.
    public var volume: Double

    public init(
        id: UUID = UUID(),
        kind: SoundKind? = nil,
        localName: String? = nil,
        bookmark: Data? = nil,
        volume: Double = 0.7
    ) {
        self.id = id
        self.kind = kind
        self.localName = localName
        self.bookmark = bookmark
        self.volume = min(max(volume, 0), 1)
    }

    private enum CodingKeys: String, CodingKey {
        case id, kind, localName, bookmark, volume
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.kind = try container.decodeIfPresent(SoundKind.self, forKey: .kind)
        self.localName = try container.decodeIfPresent(String.self, forKey: .localName)
        self.bookmark = try container.decodeIfPresent(Data.self, forKey: .bookmark)
        self.volume = min(max(try container.decodeIfPresent(Double.self, forKey: .volume) ?? 0.7, 0), 1)
    }

    /// True for a local user file layer.
    public var isLocal: Bool {
        kind == nil && bookmark != nil
    }

    /// True when the layer points at something playable.
    public var isValid: Bool {
        kind != nil || isLocal
    }

    public func clamped() -> AtmosphereLayer {
        var copy = self
        copy.volume = min(max(volume, 0), 1)
        if let name = localName {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            copy.localName = trimmed.isEmpty ? nil : String(trimmed.prefix(120))
        }
        return copy
    }
}

/// A named or in-progress combination of up to `maxLayers` audio layers.
public struct AtmosphereMix: Codable, Equatable, Identifiable {
    public static let maxLayers = 4
    public static let maxNameLength = 60
    public static let maxSleepMinutes = 480

    public var id: UUID
    public var name: String
    public var layers: [AtmosphereLayer]
    public var sleepMinutes: Int

    public init(
        id: UUID = UUID(),
        name: String = "",
        layers: [AtmosphereLayer] = [AtmosphereLayer(kind: .rain, volume: 1)],
        sleepMinutes: Int = 0
    ) {
        self.id = id
        self.name = name
        self.layers = layers
        self.sleepMinutes = sleepMinutes
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, layers, sleepMinutes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        self.layers = try container.decodeIfPresent([AtmosphereLayer].self, forKey: .layers) ?? []
        self.sleepMinutes = try container.decodeIfPresent(Int.self, forKey: .sleepMinutes) ?? 0
    }

    /// Built-in sound of the first generated layer, if any.
    public var primaryKind: SoundKind? {
        layers.compactMap(\.kind).first
    }

    /// A single built-in sound mix with an empty name.
    public static func single(_ kind: SoundKind, volume: Double = 1) -> AtmosphereMix {
        AtmosphereMix(name: "", layers: [AtmosphereLayer(kind: kind, volume: volume)], sleepMinutes: 0)
    }

    /// Removes invalid layers, duplicates built-in sounds, clamps volumes and limits.
    public func normalized() -> AtmosphereMix {
        var copy = self
        copy.name = String(
            name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(AtmosphereMix.maxNameLength)
        )
        copy.sleepMinutes = min(max(sleepMinutes, 0), AtmosphereMix.maxSleepMinutes)
        var seenKinds = Set<SoundKind>()
        var result: [AtmosphereLayer] = []
        for raw in layers {
            let layer = raw.clamped()
            guard layer.isValid else { continue }
            if let kind = layer.kind {
                guard seenKinds.insert(kind).inserted else { continue }
            }
            result.append(layer)
            if result.count >= AtmosphereMix.maxLayers { break }
        }
        copy.layers = result
        return copy
    }
}

/// Saved mixes plus the current working mix, persisted locally in `atmosphere.json`.
public struct AtmosphereLibrary: Codable, Equatable {
    public static let maxSavedMixes = 12

    public var savedMixes: [AtmosphereMix]
    public var current: AtmosphereMix
    public var volume: Double

    public init(
        savedMixes: [AtmosphereMix] = [],
        current: AtmosphereMix = .single(.rain),
        volume: Double = 0.35
    ) {
        self.savedMixes = savedMixes
        self.current = current
        self.volume = min(max(volume, 0), 1)
    }

    private enum CodingKeys: String, CodingKey {
        case savedMixes, current, volume
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let mixes = try container.decodeIfPresent([AtmosphereMix].self, forKey: .savedMixes) ?? []
        let current = try container.decodeIfPresent(AtmosphereMix.self, forKey: .current) ?? .single(.rain)
        let volume = try container.decodeIfPresent(Double.self, forKey: .volume) ?? 0.35
        let normalizedCurrent = current.normalized()
        let normalizedSaved = mixes
            .map { $0.normalized() }
            .filter { !$0.name.isEmpty && !$0.layers.isEmpty }
        self.init(
            savedMixes: Array(normalizedSaved.prefix(AtmosphereLibrary.maxSavedMixes)),
            current: normalizedCurrent.layers.isEmpty ? .single(.rain) : normalizedCurrent,
            volume: volume
        )
    }

    /// Saves the current mix under a trimmed name. A mix with the same name is replaced.
    /// Returns false for an empty name or an empty mix.
    @discardableResult
    public mutating func saveCurrent(named rawName: String) -> Bool {
        let name = String(rawName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(AtmosphereMix.maxNameLength))
        guard !name.isEmpty else { return false }
        var mix = current.normalized()
        guard !mix.layers.isEmpty else { return false }
        mix.name = name
        if let index = savedMixes.firstIndex(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            mix.id = savedMixes[index].id
            savedMixes[index] = mix
        } else {
            mix.id = UUID()
            savedMixes.insert(mix, at: 0)
        }
        if savedMixes.count > AtmosphereLibrary.maxSavedMixes {
            savedMixes = Array(savedMixes.prefix(AtmosphereLibrary.maxSavedMixes))
        }
        current.name = name
        return true
    }

    @discardableResult
    public mutating func removeSavedMix(id: UUID) -> Bool {
        guard let index = savedMixes.firstIndex(where: { $0.id == id }) else { return false }
        savedMixes.remove(at: index)
        return true
    }
}

public enum AtmosphereLibraryStore {
    public static func load(from url: URL) -> AtmosphereLibrary {
        guard let data = try? Data(contentsOf: url) else {
            return AtmosphereLibrary()
        }
        do {
            return try JSONDecoder().decode(AtmosphereLibrary.self, from: data)
        } catch {
            return AtmosphereLibrary()
        }
    }

    public static func save(_ library: AtmosphereLibrary, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(library)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}

/// Helpers for user-selected local audio files. The app never copies or uploads them.
public enum LocalAudioBookmark {
    public static let allowedExtensions: Set<String> = [
        "mp3", "m4a", "aac", "wav", "aiff", "aif", "flac", "caf"
    ]

    public static func isSupported(url: URL) -> Bool {
        allowedExtensions.contains(url.pathExtension.lowercased())
    }

    /// Creates a security-scoped bookmark when possible, with a plain bookmark fallback.
    public static func make(from url: URL) -> Data? {
        guard isSupported(url: url) else { return nil }
        if let data = try? url.bookmarkData(
            options: [.withSecurityScope],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) {
            return data
        }
        return try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    public static func resolve(_ data: Data) -> URL? {
        var stale = false
        if let url = try? URL(
            resolvingBookmarkData: data,
            options: [.withSecurityScope],
            relativeTo: nil,
            bookmarkDataIsStale: &stale
        ) {
            return url
        }
        return try? URL(
            resolvingBookmarkData: data,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &stale
        )
    }

    /// A short display label without directories or extension.
    public static func displayName(for url: URL) -> String {
        let base = url.deletingPathExtension().lastPathComponent
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return base.isEmpty ? "Audio" : String(base.prefix(120))
    }
}

/// Opt-in camera mirror preferences. The camera itself always starts only on a click.
public struct MirrorSettings: Codable, Equatable {
    public var isMirrored: Bool

    public init(isMirrored: Bool = true) {
        self.isMirrored = isMirrored
    }

    private enum CodingKeys: String, CodingKey {
        case isMirrored
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.isMirrored = (try? container.decodeIfPresent(Bool.self, forKey: .isMirrored)) ?? true
    }
}
