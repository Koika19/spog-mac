import XCTest
@testable import SpogMacCore

final class RadioTests: XCTestCase {
    func testCatalogHasAllStationsAndTracks() {
        XCTAssertEqual(RadioStation.allCases.count, 5)
        for station in RadioStation.allCases {
            let tracks = RadioCatalog.tracks(for: station)
            XCTAssertEqual(tracks.count, 6, "\(station) should have six tracks")
            for track in tracks {
                XCTAssertEqual(track.artist, "Kevin MacLeod")
                XCTAssertEqual(track.licenseName, "CC BY 4.0")
                XCTAssertEqual(track.licenseURL.absoluteString, "https://creativecommons.org/licenses/by/4.0/")
                XCTAssertEqual(track.sourceURL.host, "incompetech.com")
                let url = track.url
                XCTAssertNotNil(url)
                XCTAssertEqual(url?.scheme, "https")
                XCTAssertEqual(url?.host, "incompetech.com")
                XCTAssertTrue(url?.absoluteString.contains("/music/royalty-free/mp3-royaltyfree/") == true)
                XCTAssertFalse(url?.absoluteString.contains(" ") == true, "URL must be percent-encoded: \(track.fileName)")
                XCTAssertTrue(url?.absoluteString.hasSuffix(".mp3") == true)
            }
        }
        let ids = RadioCatalog.allTracks.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count, "Track ids should be unique")
        XCTAssertEqual(RadioCatalog.allTracks.count, 30)
    }

    func testPlaylistWrapsForwardAndBackward() {
        var playlist = RadioPlaylist(station: .study)
        XCTAssertEqual(playlist.index, 0)
        XCTAssertEqual(playlist.currentTrack?.id, "study-and-relax")
        XCTAssertEqual(playlist.next()?.id, "limit-70")
        playlist.next()
        playlist.next()
        playlist.next()
        playlist.next()
        XCTAssertEqual(playlist.index, 5)
        XCTAssertEqual(playlist.next()?.id, "study-and-relax")
        XCTAssertEqual(playlist.index, 0)
        XCTAssertEqual(playlist.previous()?.id, "night-in-venice")
        XCTAssertEqual(playlist.previous()?.id, "morning")
        XCTAssertEqual(playlist.previous()?.id, "immersed")
    }

    func testPlaylistStationSwitchResetsIndexAndSelectValidates() {
        var playlist = RadioPlaylist(station: .work, index: 4)
        XCTAssertEqual(playlist.currentTrack?.id, "local-forecast-slower")
        XCTAssertFalse(playlist.selectTrack(at: -1))
        XCTAssertFalse(playlist.selectTrack(at: 99))
        XCTAssertTrue(playlist.selectTrack(at: 2))
        XCTAssertEqual(playlist.currentTrack?.id, "apero-hour")
        playlist.selectStation(.coding)
        XCTAssertEqual(playlist.station, .coding)
        XCTAssertEqual(playlist.index, 0)
        XCTAssertEqual(playlist.currentTrack?.id, "bleeping-demo")
        XCTAssertEqual(playlist.advanceAfterFinish()?.id, "screen-saver")
    }

    func testOutOfRangeInitialIndexIsClamped() {
        var playlist = RadioPlaylist(station: .chill, index: 50)
        XCTAssertEqual(playlist.index, 5)
        XCTAssertEqual(playlist.currentTrack?.id, "starting-out-waltz")
        playlist = RadioPlaylist(station: .chill, index: -3)
        XCTAssertEqual(playlist.index, 0)
    }

    func testAttributionNamesArtistLicenseAndSource() {
        let ru = RadioCatalog.attribution(for: .ru)
        let en = RadioCatalog.attribution(for: .en)
        for text in [ru, en] {
            XCTAssertTrue(text.contains("Kevin MacLeod"))
            XCTAssertTrue(text.contains("incompetech.com"))
            XCTAssertTrue(text.contains("CC BY 4.0"))
        }
        XCTAssertTrue(ru.contains("лицензия"))
        XCTAssertTrue(en.contains("licensed"))
        XCTAssertEqual(RadioCatalog.licenseURL.absoluteString, "https://creativecommons.org/licenses/by/4.0/")
        for station in RadioStation.allCases {
            XCTAssertFalse(station.title(for: .ru).isEmpty)
            XCTAssertFalse(station.title(for: .en).isEmpty)
            XCTAssertFalse(station.subtitle(for: .ru).isEmpty)
            XCTAssertFalse(station.subtitle(for: .en).isEmpty)
            XCTAssertEqual(station.tracks.count, 6)
        }
    }

    func testRadioSettingsDefaultOffClampAndPersist() throws {
        let defaults = RadioSettings()
        XCTAssertEqual(defaults.station, .study)
        XCTAssertEqual(defaults.trackIndex, 0)
        XCTAssertEqual(defaults.volume, 0.7, accuracy: 0.0001)
        XCTAssertEqual(defaults.sleepMinutes, 0)
        XCTAssertEqual(RadioSettings.sleepOptions, [0, 15, 30, 60])

        let clamped = RadioSettings(station: .work, trackIndex: 99, volume: 4, sleepMinutes: 45)
        XCTAssertEqual(clamped.trackIndex, 5)
        XCTAssertEqual(clamped.volume, 1, accuracy: 0.0001)
        XCTAssertEqual(clamped.sleepMinutes, 0)
        let negative = RadioSettings(volume: -1, sleepMinutes: 30)
        XCTAssertEqual(negative.volume, 0, accuracy: 0.0001)
        XCTAssertEqual(negative.sleepMinutes, 30)

        // Legacy settings without the radio key keep defaults.
        let legacy = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(legacy.radio, RadioSettings())

        var settings = AppSettings()
        settings.radio = RadioSettings(station: .coding, trackIndex: 2, volume: 0.4, sleepMinutes: 15)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: try JSONEncoder().encode(settings))
        XCTAssertEqual(decoded.radio, settings.radio)

        let broken = try JSONDecoder().decode(RadioSettings.self, from: Data(#"{"station":"nope","volume":"loud","trackIndex":-4}"#.utf8))
        XCTAssertEqual(broken.station, .study)
        XCTAssertEqual(broken.trackIndex, 0)
        XCTAssertEqual(broken.volume, 0.7, accuracy: 0.0001)
    }
}
