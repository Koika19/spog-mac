import XCTest

@testable import SpogMacCore

final class NoiseTests: XCTestCase {
    func testBoundedAndDeterministic() {
        for kind in NoiseGenerator.Kind.allCases {
            var first = NoiseGenerator(kind: kind, seed: 42)
            var second = NoiseGenerator(kind: kind, seed: 42)
            for _ in 0..<2_000 {
                let sample = first.nextSample()
                XCTAssertGreaterThanOrEqual(sample, -1)
                XCTAssertLessThanOrEqual(sample, 1)
                XCTAssertEqual(sample, second.nextSample())
            }
        }
    }

    func testZeroSeedProducesVaryingSamples() {
        var generator = NoiseGenerator(kind: .white, seed: 0)
        let samples = (0..<16).map { _ in generator.nextSample() }
        XCTAssertGreaterThan(Set(samples).count, 1)
    }

    func testWAVHeaderAndPayload() {
        let wav = NoiseWAV.make(kind: .brown, seconds: 1, sampleRate: 8_000)

        XCTAssertEqual(wav.count, 44 + 8_000 * 2)
        XCTAssertEqual(
            wav.prefix(44),
            Data([
                0x52, 0x49, 0x46, 0x46, 0xA4, 0x3E, 0, 0,
                0x57, 0x41, 0x56, 0x45, 0x66, 0x6D, 0x74, 0x20,
                16, 0, 0, 0, 1, 0, 1, 0,
                0x40, 0x1F, 0, 0, 0x80, 0x3E, 0, 0,
                2, 0, 16, 0, 0x64, 0x61, 0x74, 0x61, 0x80, 0x3E, 0, 0,
            ]))
        XCTAssertTrue(wav.dropFirst(44).contains { $0 != 0 })
    }

    func testInvalidWAVArgumentsReturnEmptyData() {
        for seconds in [Double.nan, .infinity, -1, 0, .greatestFiniteMagnitude] {
            XCTAssertTrue(NoiseWAV.make(kind: .rain, seconds: seconds).isEmpty)
        }
        for sampleRate in [-1, 0, Int.max] {
            XCTAssertTrue(NoiseWAV.make(kind: .rain, sampleRate: sampleRate).isEmpty)
        }
    }
}
