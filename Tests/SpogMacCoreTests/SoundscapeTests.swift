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

    func testWavIsStereoWithExpectedSize() {
        let wav = SoundWAV.make(kind: .rain, seconds: 0.1, sampleRate: 8_000)
        func u16(_ offset: Int) -> UInt16 {
            UInt16(wav[offset]) | (UInt16(wav[offset + 1]) << 8)
        }
        func u32(_ offset: Int) -> UInt32 {
            UInt32(wav[offset]) | (UInt32(wav[offset + 1]) << 8) | (UInt32(wav[offset + 2]) << 16) | (UInt32(wav[offset + 3]) << 24)
        }
        XCTAssertEqual(u16(22), 2, "soundscapes should be stereo")
        XCTAssertEqual(u16(34), 16)
        XCTAssertEqual(u32(24), 8_000)
        XCTAssertEqual(u32(40), 800 * 4)
        XCTAssertEqual(wav.count, 44 + 800 * 4)
    }

    func testFullAmbientLoopIsSeamlessAndBounded() {
        for kind in [SoundKind.rain, .ocean, .wind, .fire] {
            let wav = SoundWAV.make(kind: kind, sampleRate: 8_000)
            let frames = Int(kind.loopSeconds * 8_000)
            XCTAssertEqual(wav.count, 44 + frames * 4, "\(kind) full loop size")
            func sample(_ frame: Int, _ channel: Int) -> Int32 {
                let offset = 44 + (frame * 2 + channel) * 2
                return Int32(Int16(bitPattern: UInt16(wav[offset]) | (UInt16(wav[offset + 1]) << 8)))
            }
            let first = sample(0, 0)
            let last = sample(frames - 1, 0)
            let boundaryStep = abs(first - last)
            var sumSquares = 0.0
            var peak: Int32 = 0
            for frame in stride(from: 0, to: frames, by: 7) {
                let value = sample(frame, 0)
                sumSquares += Double(value) * Double(value)
                peak = max(peak, abs(value))
            }
            let rms = sqrt(sumSquares / Double((frames + 6) / 7))
            XCTAssertLessThan(Double(boundaryStep), rms * 3.5, "\(kind) has a seam at the loop point")
            XCTAssertTrue(first != 0 || last != 0, "\(kind) is silent")
            XCTAssertLessThan(peak, 32_767, "\(kind) clips")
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
