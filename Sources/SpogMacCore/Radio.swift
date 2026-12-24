import Foundation

/// A remote radio track. All bundled catalog entries are by Kevin MacLeod
/// (incompetech.com), licensed under Creative Commons Attribution 4.0.
public struct RadioTrack: Equatable, Identifiable {
    public let id: String
    public let title: String
    public let artist: String
    public let fileName: String
    public let licenseName: String
    public let licenseURL: URL
    public let sourceURL: URL

    public init(
        id: String,
        title: String,
        artist: String = RadioCatalog.artist,
        fileName: String,
        licenseName: String = RadioCatalog.licenseName,
        licenseURL: URL = RadioCatalog.licenseURL,
        sourceURL: URL = RadioCatalog.sourceURL
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.fileName = fileName
        self.licenseName = licenseName
        self.licenseURL = licenseURL
        self.sourceURL = sourceURL
    }

    /// Streaming URL on incompetech.com. Built with URLComponents so spaces
    /// and other filename characters are percent-encoded correctly.
    public var url: URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "incompetech.com"
        components.path = "/music/royalty-free/mp3-royaltyfree/\(fileName)"
        return components.url
    }
}

/// Curated radio stations for study, work, coding, calm rest and upbeat tasks.
public enum RadioStation: String, CaseIterable, Identifiable, Codable {
    case study
    case work
    case coding
    case chill
    case upbeat

    public var id: String { rawValue }

    public func title(for language: AppLanguage) -> String {
        switch (self, language) {
        case (.study, .ru): return "Учёба"
        case (.study, .en): return "Study"
        case (.work, .ru): return "Работа"
        case (.work, .en): return "Work"
        case (.coding, .ru): return "Кодинг"
        case (.coding, .en): return "Coding"
        case (.chill, .ru): return "Отдых"
        case (.chill, .en): return "Chill"
        case (.upbeat, .ru): return "Бодрое"
        case (.upbeat, .en): return "Upbeat"
        }
    }

    public func subtitle(for language: AppLanguage) -> String {
        switch (self, language) {
        case (.study, .ru): return "Спокойная инструментальная музыка для учёбы"
        case (.study, .en): return "Calm instrumental music for studying"
        case (.work, .ru): return "Тёплый ненавязчивый фон для работы"
        case (.work, .en): return "Warm unobtrusive background for work"
        case (.coding, .ru): return "Мягкая электроника и ритм для кода"
        case (.coding, .en): return "Soft electronics and rhythm for coding"
        case (.chill, .ru): return "Медленное пианино и спокойные пьесы"
        case (.chill, .en): return "Slow piano and gentle pieces"
        case (.upbeat, .ru): return "Бодрые мелодии для уборки и дел"
        case (.upbeat, .en): return "Upbeat tunes for chores and errands"
        }
    }

    public var iconName: String {
        switch self {
        case .study: return "book.fill"
        case .work: return "briefcase.fill"
        case .coding: return "chevron.left.forwardslash.chevron.right"
        case .chill: return "moon.stars.fill"
        case .upbeat: return "sparkles"
        }
    }

    public var tracks: [RadioTrack] {
        RadioCatalog.tracks(for: self)
    }
}

public enum RadioCatalog {
    public static let artist = "Kevin MacLeod"
    public static let licenseName = "CC BY 4.0"
    public static let licenseURL = URL(string: "https://creativecommons.org/licenses/by/4.0/")!
    public static let sourceURL = URL(string: "https://incompetech.com/music/royalty-free/")!

    private static func track(_ id: String, _ title: String, _ file: String) -> RadioTrack {
        RadioTrack(id: id, title: title, fileName: file)
    }

    public static func tracks(for station: RadioStation) -> [RadioTrack] {
        switch station {
        case .study:
            return [
                track("study-and-relax", "Study And Relax", "Study And Relax.mp3"),
                track("limit-70", "Limit 70", "Limit 70.mp3"),
                track("late-night-radio", "Late Night Radio", "Late Night Radio.mp3"),
                track("immersed", "Immersed", "Immersed.mp3"),
                track("morning", "Morning", "Morning.mp3"),
                track("night-in-venice", "Night in Venice", "Night in Venice.mp3"),
            ]
        case .work:
            return [
                track("airport-lounge", "Airport Lounge", "Airport Lounge.mp3"),
                track("jazz-brunch", "Jazz Brunch", "Jazz Brunch.mp3"),
                track("apero-hour", "Apero Hour", "Apero Hour.mp3"),
                track("george-street-shuffle", "George Street Shuffle", "George Street Shuffle.mp3"),
                track("local-forecast-slower", "Local Forecast - Slower", "Local Forecast - Slower.mp3"),
                track("sidewalk-shade-slower", "Sidewalk Shade - slower", "Sidewalk Shade - slower.mp3"),
            ]
        case .coding:
            return [
                track("bleeping-demo", "Bleeping Demo", "Bleeping Demo.mp3"),
                track("screen-saver", "Screen Saver", "Screen Saver.mp3"),
                track("energizing", "Energizing", "Energizing.mp3"),
                track("galactic-rap", "Galactic Rap", "Galactic Rap.mp3"),
                track("airship-serenity", "Airship Serenity", "Airship Serenity.mp3"),
                track("equatorial-complex", "Equatorial Complex", "Equatorial Complex.mp3"),
            ]
        case .chill:
            return [
                track("touching-moments-two", "Touching Moments Two - Higher", "Touching Moments Two - Higher.mp3"),
                track("valse-gymnopedie", "Valse Gymnopedie", "Valse Gymnopedie.mp3"),
                track("universal", "Universal", "Universal.mp3"),
                track("grand-dark-waltz-trio", "Grand Dark Waltz Trio Allegro", "Grand Dark Waltz Trio Allegro.mp3"),
                track("joeys-formal-waltz", "Joey's Formal Waltz - Unscented", "Joey's Formal Waltz - Unscented.mp3"),
                track("starting-out-waltz", "Starting Out Waltz Allegretto", "Starting Out Waltz Allegretto.mp3"),
            ]
        case .upbeat:
            return [
                track("voxel-revolution", "Voxel Revolution", "Voxel Revolution.mp3"),
                track("newer-wave", "Newer Wave", "Newer Wave.mp3"),
                track("cloud-dancer", "Cloud Dancer", "Cloud Dancer.mp3"),
                track("carpe-diem", "Carpe Diem", "Carpe Diem.mp3"),
                track("island-meet-and-greet", "Island Meet and Greet", "Island Meet and Greet.mp3"),
                track("paradise-found", "Paradise Found", "Paradise_Found.mp3"),
            ]
        }
    }

    public static var allTracks: [RadioTrack] {
        RadioStation.allCases.flatMap { tracks(for: $0) }
    }

    /// Plain-text attribution shown with the player.
    public static func attribution(for language: AppLanguage) -> String {
        switch language {
        case .ru: return "Музыка: \(artist) (incompetech.com), лицензия \(licenseName)"
        case .en: return "Music: \(artist) (incompetech.com), licensed under \(licenseName)"
        }
    }
}

/// Persisted radio preferences. The player itself never starts on launch.
public struct RadioSettings: Codable, Equatable {
    public var station: RadioStation
    public var trackIndex: Int
    public var volume: Double
    public var sleepMinutes: Int

    public static let sleepOptions = [0, 15, 30, 60]

    public init(
        station: RadioStation = .study,
        trackIndex: Int = 0,
        volume: Double = 0.7,
        sleepMinutes: Int = 0
    ) {
        self.station = station
        self.trackIndex = trackIndex
        self.volume = min(max(volume.isFinite ? volume : 0.7, 0), 1)
        let count = RadioCatalog.tracks(for: station).count
        self.trackIndex = count > 0 ? min(max(trackIndex, 0), count - 1) : 0
        self.sleepMinutes = Self.sleepOptions.contains(sleepMinutes) ? sleepMinutes : 0
    }

    private enum CodingKeys: String, CodingKey {
        case station, trackIndex, volume, sleepMinutes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let station = (try? container.decodeIfPresent(RadioStation.self, forKey: .station)) ?? .study
        let trackIndex = (try? container.decodeIfPresent(Int.self, forKey: .trackIndex)) ?? 0
        let volume = (try? container.decodeIfPresent(Double.self, forKey: .volume)) ?? 0.7
        let sleepMinutes = (try? container.decodeIfPresent(Int.self, forKey: .sleepMinutes)) ?? 0
        self.init(station: station, trackIndex: trackIndex, volume: volume, sleepMinutes: sleepMinutes)
    }
}

/// Small deterministic playlist state machine for sequential radio playback.
public struct RadioPlaylist: Equatable {
    public private(set) var station: RadioStation
    public private(set) var index: Int

    public init(station: RadioStation = .study, index: Int = 0) {
        self.station = station
        let tracks = RadioCatalog.tracks(for: station)
        self.index = tracks.isEmpty ? 0 : min(max(index, 0), tracks.count - 1)
    }

    public var tracks: [RadioTrack] {
        RadioCatalog.tracks(for: station)
    }

    public var currentTrack: RadioTrack? {
        let items = tracks
        guard items.indices.contains(index) else { return nil }
        return items[index]
    }

    public mutating func selectStation(_ newStation: RadioStation) {
        station = newStation
        index = 0
    }

    @discardableResult
    public mutating func selectTrack(at newIndex: Int) -> Bool {
        guard tracks.indices.contains(newIndex) else { return false }
        index = newIndex
        return true
    }

    /// Advances to the next track, wrapping around the station.
    @discardableResult
    public mutating func next() -> RadioTrack? {
        let count = tracks.count
        guard count > 0 else { return nil }
        index = (index + 1) % count
        return currentTrack
    }

    /// Moves to the previous track, wrapping around the station.
    @discardableResult
    public mutating func previous() -> RadioTrack? {
        let count = tracks.count
        guard count > 0 else { return nil }
        index = (index - 1 + count) % count
        return currentTrack
    }

    /// Called when the current track finishes; behaves like radio auto-next.
    @discardableResult
    public mutating func advanceAfterFinish() -> RadioTrack? {
        next()
    }
}
