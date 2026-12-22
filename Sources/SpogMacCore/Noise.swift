import Foundation

public struct NoiseGenerator {
    public enum Kind: String, CaseIterable, Codable {
        case white
        case pink
        case brown
        case rain
    }

    public let kind: Kind

    private var state: UInt64
    private var brown = 0.0
    private var pinkLow = 0.0
    private var pinkMid = 0.0
    private var pinkHigh = 0.0
    private var previousWhite = 0.0

    public init(kind: Kind, seed: UInt64 = 7) {
        self.kind = kind
        self.state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    private mutating func uniform() -> Double {
        state ^= state >> 12
        state ^= state << 25
        state ^= state >> 27
        let randomBits = state &* 2_685_821_657_736_338_717
        return Double(randomBits >> 11) / 9_007_199_254_740_992.0 * 2 - 1
    }

    public mutating func nextSample() -> Double {
        let white = uniform()
        let raw: Double
        switch kind {
        case .white:
            raw = white * 0.5
        case .brown:
            brown = (brown + 0.02 * white) / 1.02
            raw = brown * 3.5
        case .pink:
            pinkLow = 0.99765 * pinkLow + 0.0990460 * white
            pinkMid = 0.96300 * pinkMid + 0.2965164 * white
            pinkHigh = 0.57000 * pinkHigh + 1.0526913 * white
            raw = (pinkLow + pinkMid + pinkHigh + 0.1848 * white) * 0.15
        case .rain:
            brown = (brown + 0.02 * white) / 1.02
            let drop = (white - previousWhite) * 0.7
            previousWhite = white
            raw = drop + brown * 1.2
        }
        return max(-1, min(1, raw))
    }
}

public enum NoiseWAV {
    // Limit in-memory PCM payloads to 20 MB.
    private static let maximumSampleCount = 10_000_000

    /// Encodes mono 16-bit PCM. Returns empty data for invalid or oversized clips.
    public static func make(
        kind: NoiseGenerator.Kind,
        seconds: Double = 4,
        sampleRate: Int = 44_100,
        seed: UInt64 = 7
    ) -> Data {
        guard seconds.isFinite, seconds > 0,
            let rate = UInt32(exactly: sampleRate), rate > 0, rate <= UInt32.max / 2
        else {
            return Data()
        }
        let requestedSamples = seconds * Double(rate)
        guard requestedSamples <= Double(maximumSampleCount) else { return Data() }

        let sampleCount = max(1, Int(requestedSamples))
        let dataSize = UInt32(sampleCount * 2)
        var data = Data(capacity: 44 + Int(dataSize))

        func appendLittleEndian<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: "RIFF".utf8)
        appendLittleEndian(36 + dataSize)
        data.append(contentsOf: "WAVEfmt ".utf8)
        appendLittleEndian(UInt32(16))
        appendLittleEndian(UInt16(1))  // PCM format
        appendLittleEndian(UInt16(1))  // Mono
        appendLittleEndian(rate)
        appendLittleEndian(rate * 2)
        appendLittleEndian(UInt16(2))  // Bytes per frame
        appendLittleEndian(UInt16(16))  // Bits per sample
        data.append(contentsOf: "data".utf8)
        appendLittleEndian(dataSize)

        var generator = NoiseGenerator(kind: kind, seed: seed)
        for _ in 0..<sampleCount {
            appendLittleEndian(Int16(generator.nextSample() * 32_767 * 0.6))
        }
        return data
    }
}
