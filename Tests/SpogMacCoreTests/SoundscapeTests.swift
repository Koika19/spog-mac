import XCTest

@testable import SpogMacCore

final class SoundscapeTests: XCTestCase {
    func testEverySoundProducesAudibleAudio() {
        for kind in SoundKind.allCases {
            let wav = SoundWAV.make(kind: kind, seconds: 0.25, sampleRate: 8_000)
            XCTAssertGreaterThan(wav.count, 44 + 100, "\(kind) produced too little audio")
            XCTAssertTrue(wav.dropFirst(44).contains { $0 != 0 }, "\(kind) is silent")
            XCTAssertEqual(String(decoding: wav.prefix(4), as: UTF8.self), "RIFF")
        }
    }

    func testAmbientAndMusicGroups() {
        XCTAssertFalse(SoundKind.ambientKinds.isEmpty)
        XCTAssertFalse(SoundKind.musicKinds.isEmpty)
        XCTAssertEqual(SoundKind.ambientKinds.count + SoundKind.musicKinds.count, SoundKind.allCases.count)
        XCTAssertTrue(SoundKind.ambientKinds.allSatisfy { !$0.isMusic })
        XCTAssertTrue(SoundKind.musicKinds.allSatisfy { $0.isMusic })
    }

    func testDeterministicOutput() {
        for kind in [SoundKind.rain, .fire, .coding, .cleaning] {
            let first = SoundWAV.make(kind: kind, seconds: 0.3, sampleRate: 8_000, seed: 11)
            let second = SoundWAV.make(kind: kind, seconds: 0.3, sampleRate: 8_000, seed: 11)
            XCTAssertEqual(first, second, "\(kind) is not deterministic")
        }
    }

    func testRainAndMusicDiffer() {
        let rain = SoundWAV.make(kind: .rain, seconds: 0.4, sampleRate: 8_000)
        let white = SoundWAV.make(kind: .white, seconds: 0.4, sampleRate: 8_000)
        let study = SoundWAV.make(kind: .study, seconds: 0.4, sampleRate: 8_000)
        let coding = SoundWAV.make(kind: .coding, seconds: 0.4, sampleRate: 8_000)
        XCTAssertNotEqual(rain, white)
        XCTAssertNotEqual(study, coding)
    }

    func testInvalidArgumentsReturnEmptyData() {
        for seconds in [Double.nan, .infinity, -1, 0, .greatestFiniteMagnitude] {
            XCTAssertTrue(SoundWAV.make(kind: .rain, seconds: seconds).isEmpty)
        }
        for sampleRate in [-1, 0, Int.max] {
            XCTAssertTrue(SoundWAV.make(kind: .study, seconds: 1, sampleRate: sampleRate).isEmpty)
        }
    }

    func testLoopLengthsArePositiveAndCompact() {
        for kind in SoundKind.allCases {
            XCTAssertGreaterThan(kind.loopSeconds, 3)
            XCTAssertLessThan(kind.loopSeconds, 40)
        }
    }

    func testLanguageSettingRoundTrips() throws {
        var settings = AppSettings()
        XCTAssertNil(settings.language)
        settings.language = .en
        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(decoded.language, .en)
        settings.language = .ru
        let dataRU = try JSONEncoder().encode(settings)
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: dataRU).language, .ru)
    }
}
