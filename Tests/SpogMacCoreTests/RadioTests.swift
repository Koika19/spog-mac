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
}
