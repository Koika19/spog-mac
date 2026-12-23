import Foundation

/// Every sound bundled into Spog's offline atmosphere engine.
/// Ambient kinds are filtered-noise soundscapes; music kinds are short
/// procedurally composed loops rendered on device.
public enum SoundKind: String, CaseIterable, Codable {
    // Ambient
    case white
    case pink
    case brown
    case rain
    case ocean
    case wind
    case forest
    case fire
    case stream
    case night
    case cafe
    // Music
    case study
    case coding
    case work
    case cleaning
    case piano

    public var isMusic: Bool {
        switch self {
        case .study, .coding, .work, .cleaning, .piano:
            return true
        case .white, .pink, .brown, .rain, .ocean, .wind, .forest, .fire, .stream, .night, .cafe:
            return false
        }
    }

    public static var ambientKinds: [SoundKind] {
        allCases.filter { !$0.isMusic }
    }

    public static var musicKinds: [SoundKind] {
        allCases.filter { $0.isMusic }
    }

    /// Loop length in seconds. Ambient beds are longer so the repeat is less noticeable.
    public var loopSeconds: Double {
        switch self {
        case .white, .pink, .brown:
            return 6
        case .rain, .ocean, .wind, .forest, .fire, .stream, .night, .cafe:
            return 12
        case .study:
            return 16 * 60 / 68
        case .coding:
            return 16 * 60 / 84
        case .work:
            return 16 * 60 / 100
        case .cleaning:
            return 32 * 60 / 118
        case .piano:
            return 16 * 60 / 64
        }
    }
}

private struct SoundRandom {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    mutating func signed() -> Double {
        state ^= state >> 12
        state ^= state << 25
        state ^= state >> 27
        let bits = state &* 2_685_821_657_736_338_717
        return Double(bits >> 11) / 9_007_199_254_740_992.0 * 2 - 1
    }

    mutating func unit() -> Double {
        (signed() + 1) * 0.5
    }
}

/// Stateful generator for the ambient soundscapes. Every output is bounded to [-1, 1].
private struct AmbientRenderer {
    let kind: SoundKind
    let sampleRate: Double
    var rng: SoundRandom
    var time: Double = 0

    // Shared filters and generator state.
    private var lp1 = 0.0
    private var lp2 = 0.0
    private var hp = 0.0
    private var brown = 0.0
    private var pinkLow = 0.0
    private var pinkMid = 0.0
    private var pinkHigh = 0.0
    private var previousWhite = 0.0

    // Droplets / crackles / water bubbles.
    private let voiceCount = 4
    private var voicePhase: [Double]
    private var voiceEnv: [Double]
    private var voiceInc: [Double]
    private var voiceDecay: [Double]
    private var voiceCursor = 0

    // Birds, clinks, and other scheduled events.
    private var eventStart = 0.0
    private var eventFrequency = 0.0
    private var eventDuration = 0.0
    private var eventPhase = 0.0
    private var eventNote = 0
    private var eventNotesLeft = 0
    private var nextEvent = 0.8

    init(kind: SoundKind, sampleRate: Double, seed: UInt64) {
        self.kind = kind
        self.sampleRate = sampleRate
        self.rng = SoundRandom(seed: seed)
        self.voicePhase = Array(repeating: 0, count: 4)
        self.voiceEnv = Array(repeating: 0, count: 4)
        self.voiceInc = Array(repeating: 0, count: 4)
        self.voiceDecay = Array(repeating: 0.99, count: 4)
    }

    private func coefficient(cutoff: Double) -> Double {
        1 - exp(-2 * Double.pi * cutoff / sampleRate)
    }

    private mutating func pink(_ white: Double) -> Double {
        pinkLow = 0.99765 * pinkLow + 0.0990460 * white
        pinkMid = 0.96300 * pinkMid + 0.2965164 * white
        pinkHigh = 0.57000 * pinkHigh + 1.0526913 * white
        return (pinkLow + pinkMid + pinkHigh + 0.1848 * white) * 0.15
    }

    private mutating func triggerDroplet(amplitude: Double, frequency: Double, decaySeconds: Double) {
        voicePhase[voiceCursor] = 0
        voiceEnv[voiceCursor] = amplitude
        voiceInc[voiceCursor] = 2 * Double.pi * frequency / sampleRate
        voiceDecay[voiceCursor] = exp(-1 / (max(decaySeconds, 0.001) * sampleRate))
        voiceCursor = (voiceCursor + 1) % voiceCount
    }

    private mutating func voices() -> Double {
        var sum = 0.0
        for index in 0..<voiceCount {
            guard voiceEnv[index] > 0.0004 else { continue }
            voicePhase[index] += voiceInc[index]
            sum += sin(voicePhase[index]) * voiceEnv[index]
            voiceEnv[index] *= voiceDecay[index]
        }
        return sum
    }

    mutating func nextSample() -> Double {
        time += 1 / sampleRate
        let white = rng.signed()
        let value: Double

        switch kind {
        case .white:
            value = white * 0.32

        case .pink:
            value = pink(white) * 1.4

        case .brown:
            brown = (brown + 0.02 * white) / 1.02
            value = brown * 2.8

        case .rain:
            // Low rumble of heavy rain on the roof and distant wash.
            lp1 += coefficient(cutoff: 190) * (white - lp1)
            lp2 += coefficient(cutoff: 1400) * (white - lp2)
            let rumble = lp1 * 1.5
            let wash = lp2 * 0.8
            // Steady high-frequency patter, gently breathing.
            hp += coefficient(cutoff: 2400) * (white - hp)
            let hiss = (white - hp) * 0.13
            let breathing = 0.82 + 0.18 * sin(time * 0.63) + 0.08 * sin(time * 1.91 + 0.7)
            // Individual drops hitting leaves and windows.
            if rng.unit() < 0.0021 {
                let amplitude = 0.07 + 0.16 * rng.unit()
                let frequency = 1200 + rng.unit() * 4200
                let decay = 0.006 + rng.unit() * 0.02
                triggerDroplet(amplitude: amplitude, frequency: frequency, decaySeconds: decay)
            }
            let drops = voices()
            // Occasional deeper plink.
            if rng.unit() < 0.00011 {
                triggerDroplet(amplitude: 0.16, frequency: 520 + rng.unit() * 380, decaySeconds: 0.055)
            }
            value = rumble * 0.9 + wash * 0.55 + hiss * breathing + drops

        case .ocean:
            let slow = 0.5 + 0.5 * sin(time * 2 * Double.pi / 8.4)
            let slow2 = 0.5 + 0.5 * sin(time * 2 * Double.pi / 13.7 + 1.2)
            let swell = pow(slow, 2.3) * 0.75 + 0.25 * slow2
            lp1 += coefficient(cutoff: 520) * (white - lp1)
            hp += coefficient(cutoff: 1800) * (white - hp)
            let foam = (white - hp) * 0.16 * pow(swell, 2.4)
            let body = lp1 * (0.35 + 0.95 * swell) * 1.55
            value = body + foam + brown * 0.25
            brown = (brown + 0.015 * white) / 1.015

        case .wind:
            lp1 += coefficient(cutoff: 230) * (white - lp1)
            lp2 += coefficient(cutoff: 760) * (white - lp2)
            let wave = 0.5 + 0.5 * sin(time * 2 * Double.pi / 9.3 + 0.7 * sin(time * 2 * Double.pi / 4.1))
            let gust = pow(wave, 1.7)
            let air = (lp2 - lp1)
            value = lp1 * (0.9 + 1.6 * gust) + air * (0.55 + 1.35 * gust) + hp * 0.05

        case .forest:
            // Leaves rustling in a light breeze.
            lp1 += coefficient(cutoff: 650) * (white - lp1)
            hp += coefficient(cutoff: 3200) * (white - hp)
            let breeze = 0.55 + 0.45 * sin(time * 0.41) * sin(time * 0.17 + 1.1)
            let leaves = (white - hp) * 0.075 * breeze
            let lowWind = lp1 * 0.9
            // Soft bird phrases.
            let bird = updateBird(white: white)
            value = lowWind + leaves + bird

        case .fire:
            brown = (brown + 0.03 * white) / 1.03
            lp1 += coefficient(cutoff: 420) * (white - lp1)
            let flame = brown * 1.05 + lp1 * 0.35
            // Crackling embers: short bright noise bursts.
            if rng.unit() < 0.0011 {
                triggerDroplet(
                    amplitude: 0.12 + 0.32 * rng.unit(),
                    frequency: 0,
                    decaySeconds: 0.004 + rng.unit() * 0.016
                )
                voiceInc[voiceCursor == 0 ? voiceCount - 1 : voiceCursor - 1] = 0
            }
            let crackleNoise = (white - previousWhite) * 3.4
            previousWhite = white
            var crackles = 0.0
            for index in 0..<voiceCount where voiceEnv[index] > 0.0004 {
                crackles += crackleNoise * voiceEnv[index] * (index % 2 == 0 ? 1 : 0.6)
                voiceEnv[index] *= voiceDecay[index]
            }
            value = flame * 0.95 + crackles

        case .stream:
            lp1 += coefficient(cutoff: 2800) * (white - lp1)
            lp2 += coefficient(cutoff: 420) * (white - lp2)
            let band = (lp1 - lp2) * 0.55
            let bubble = 0.72 + 0.28 * sin(time * 2 * Double.pi * 4.3 + 0.8 * sin(time * 2 * Double.pi * 1.1))
            // Gurgles: tiny rising chirps.
            if rng.unit() < 0.0013 {
                triggerDroplet(
                    amplitude: 0.04 + 0.06 * rng.unit(),
                    frequency: 380 + rng.unit() * 900,
                    decaySeconds: 0.012 + rng.unit() * 0.02
                )
            }
            let gurgle = voices()
            value = band * bubble * 1.25 + gurgle

        case .night:
            brown = (brown + 0.012 * white) / 1.012
            lp1 += coefficient(cutoff: 260) * (white - lp1)
            let air = brown * 0.7 + lp1 * 0.5
            // Crickets: a few high carriers gated by fast pulses and slow cycles.
            let carrierA = 3980 + 24 * sin(time * 0.7)
            let carrierB = 4420 + 18 * sin(time * 0.53 + 1.2)
            let pulseA = 0.5 + 0.5 * sin(time * 2 * Double.pi * 24)
            let pulseB = 0.5 + 0.5 * sin(time * 2 * Double.pi * 19 + 0.8)
            let cycleA = max(0, sin(time * 2 * Double.pi / 5.3 + 0.3))
            let cycleB = max(0, sin(time * 2 * Double.pi / 7.1 + 2.0))
            let cricket = (sin(eventPhase + time * 2 * Double.pi * carrierA) * pow(pulseA, 3) * pow(cycleA, 2)
                + sin(time * 2 * Double.pi * carrierB + 1.9) * pow(pulseB, 3) * pow(cycleB, 2)) * 0.045
            value = air * 0.75 + cricket

        case .cafe:
            // Soft murky room tone, like a busy but distant cafe.
            lp1 += coefficient(cutoff: 1100) * (white - lp1)
            lp2 += coefficient(cutoff: 220) * (white - lp2)
            let murmur = (lp1 - lp2 * 0.7) * 0.9
            let chatter = 0.62
                + 0.18 * sin(time * 2 * Double.pi * 0.31)
                + 0.12 * sin(time * 2 * Double.pi * 0.57 + 1.4)
                + 0.08 * sin(time * 2 * Double.pi * 0.89 + 0.2)
            let room = brown * 0.6
            let clink = updateClink()
            value = murmur * chatter + room + clink

        default:
            value = white * 0.3
        }

        return max(-1, min(1, value))
    }

    private mutating func updateBird(white: Double) -> Double {
        if eventNotesLeft > 0 {
            let elapsed = time - eventStart
            if elapsed < eventDuration {
                let progress = elapsed / eventDuration
                let sweep = 0.86 + 0.28 * progress
                let vibrato = 1 + 0.012 * sin(elapsed * 2 * Double.pi * 28)
                eventPhase += 2 * Double.pi * eventFrequency * sweep * vibrato / sampleRate
                let envelope = sin(Double.pi * progress)
                return sin(eventPhase) * envelope * 0.085
            }
            eventNotesLeft -= 1
            if eventNotesLeft > 0 {
                // Short gap, then another syllable.
                eventStart = time + 0.045
                eventDuration = 0.06 + rng.unit() * 0.06
                eventFrequency = 2500 + rng.unit() * 1900
                eventPhase = 0
            } else {
                nextEvent = time + 1.6 + rng.unit() * 4.2
            }
        } else if time >= nextEvent {
            eventNotesLeft = 2 + Int(rng.unit() * 2.4)
            eventStart = time
            eventDuration = 0.08 + rng.unit() * 0.07
            eventFrequency = 2500 + rng.unit() * 1900
            eventPhase = 0
        }
        _ = white
        return 0
    }

    private mutating func updateClink() -> Double {
        if eventNotesLeft > 0 {
            let elapsed = time - eventStart
            if elapsed < eventDuration {
                eventPhase += voiceInc[0]
                let envelope = exp(-elapsed * 14)
                return (sin(eventPhase) + 0.35 * sin(eventPhase * 2.01)) * envelope * voiceEnv[0]
            }
            eventNotesLeft = 0
            nextEvent = time + 2.5 + rng.unit() * 5.5
        } else if time >= nextEvent {
            eventNotesLeft = 1
            eventStart = time
            eventDuration = 0.7
            eventPhase = 0
            voiceInc[0] = 2 * Double.pi * (1900 + rng.unit() * 2100) / sampleRate
            voiceEnv[0] = 0.025 + rng.unit() * 0.025
        }
        return 0
    }
}

/// Procedural music loops composed into a circular buffer, so notes that cross
/// the loop boundary wrap around and the track repeats without a seam.
private struct MusicRenderer {
    let kind: SoundKind
    let sampleRate: Double
    let loopLength: Int
    var rng: SoundRandom
    var buffer: [Double]

    init(kind: SoundKind, sampleRate: Double, loopLength: Int, seed: UInt64) {
        self.kind = kind
        self.sampleRate = sampleRate
        self.loopLength = loopLength
        self.rng = SoundRandom(seed: seed &+ 17)
        self.buffer = Array(repeating: 0, count: loopLength)
    }

    private static func frequency(midi: Int) -> Double {
        440 * pow(2, Double(midi - 69) / 12)
    }

    private mutating func addTone(
        midi: Int,
        start: Double,
        duration: Double,
        amplitude: Double,
        attack: Double = 0.008,
        decay: Double = 0,
        release: Double = 0.08,
        harmonics: [(Double, Double)] = [(1, 1)]
    ) {
        addFrequencyTone(
            frequency: MusicRenderer.frequency(midi: midi),
            start: start,
            duration: duration,
            amplitude: amplitude,
            attack: attack,
            decay: decay,
            release: release,
            harmonics: harmonics
        )
    }

    private mutating func addFrequencyTone(
        frequency: Double,
        start: Double,
        duration: Double,
        amplitude: Double,
        attack: Double = 0.008,
        decay: Double = 0,
        release: Double = 0.08,
        harmonics: [(Double, Double)] = [(1, 1)]
    ) {
        guard frequency > 0, duration > 0, amplitude != 0 else { return }
        let startIndex = Int(start * sampleRate)
        let count = max(2, Int(duration * sampleRate))
        let cycles = 2 * Double.pi * frequency / sampleRate
        var index = ((startIndex % loopLength) + loopLength) % loopLength
        for sampleIndex in 0..<count {
            let t = Double(sampleIndex) / sampleRate
            var envelope = 1.0
            if attack > 0 && t < attack {
                envelope = t / attack
            }
            if release > 0 {
                let remaining = duration - t
                if remaining < release {
                    envelope *= max(0, remaining / release)
                }
            }
            if decay > 0 {
                envelope *= exp(-decay * t)
            }
            if envelope < 0.00001 {
                if decay > 0 && t > attack && remainingSafe(t, duration, release) {
                    break
                }
            }
            var value = 0.0
            for (multiple, weight) in harmonics {
                value += sin(cycles * multiple * Double(sampleIndex)) * weight
            }
            buffer[index] += value * envelope * amplitude
            index += 1
            if index == loopLength { index = 0 }
        }
    }

    private func remainingSafe(_ t: Double, _ duration: Double, _ release: Double) -> Bool {
        t < duration - release
    }

    private mutating func addPad(chord: [Int], start: Double, duration: Double, amplitude: Double) {
        for (offset, note) in chord.enumerated() {
            let detune = offset % 2 == 0 ? 1.0015 : 0.9985
            let frequency = MusicRenderer.frequency(midi: note) * detune
            addFrequencyTone(
                frequency: frequency,
                start: start,
                duration: duration,
                amplitude: amplitude,
                attack: min(0.9, duration * 0.3),
                release: min(1.2, duration * 0.35),
                harmonics: [(1, 1), (2, 0.22)]
            )
        }
    }

    private mutating func addPluck(midi: Int, start: Double, amplitude: Double, decay: Double, duration: Double = 1.4, bright: Bool = false) {
        let harmonics: [(Double, Double)] = bright
            ? [(1, 1), (2, 0.42), (3, 0.2), (4, 0.08)]
            : [(1, 1), (2, 0.28), (3, 0.1)]
        addTone(
            midi: midi,
            start: start,
            duration: duration,
            amplitude: amplitude,
            attack: 0.004,
            decay: decay,
            release: min(0.25, duration * 0.3),
            harmonics: harmonics
        )
    }

    private mutating func addBass(midi: Int, start: Double, duration: Double, amplitude: Double, decay: Double = 2) {
        addTone(
            midi: midi,
            start: start,
            duration: duration,
            amplitude: amplitude,
            attack: 0.006,
            decay: decay,
            release: min(0.12, duration * 0.3),
            harmonics: [(1, 1), (2, 0.18), (3, 0.05)]
        )
    }

    private mutating func addKick(start: Double, amplitude: Double) {
        let count = Int(0.32 * sampleRate)
        var index = ((Int(start * sampleRate) % loopLength) + loopLength) % loopLength
        var phase = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let frequency = 46 + 95 * exp(-t * 34)
            phase += 2 * Double.pi * frequency / sampleRate
            let envelope = exp(-t * 13) * min(1, t / 0.002)
            buffer[index] += sin(phase) * envelope * amplitude
            index += 1
            if index == loopLength { index = 0 }
        }
    }

    private mutating func addSnare(start: Double, amplitude: Double) {
        let count = Int(0.24 * sampleRate)
        var index = ((Int(start * sampleRate) % loopLength) + loopLength) % loopLength
        var previous = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let noise = rng.signed()
            let high = noise - previous * 0.72
            previous = noise
            let envelope = exp(-t * 24)
            let body = sin(2 * Double.pi * 185 * t) * exp(-t * 32) * 0.45
            buffer[index] += (high * 0.8 + body) * envelope * amplitude
            index += 1
            if index == loopLength { index = 0 }
        }
    }

    private mutating func addClap(start: Double, amplitude: Double) {
        let count = Int(0.26 * sampleRate)
        var index = ((Int(start * sampleRate) % loopLength) + loopLength) % loopLength
        var previous = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let noise = rng.signed()
            let high = noise - previous * 0.6
            previous = noise
            let bursts = exp(-pow((t - 0.012) / 0.004, 2)) + exp(-pow((t - 0.026) / 0.005, 2))
            let envelope = max(exp(-t * 22), bursts * 0.9) * min(1, t / 0.001)
            buffer[index] += high * envelope * amplitude
            index += 1
            if index == loopLength { index = 0 }
        }
    }

    private mutating func addHat(start: Double, amplitude: Double, decay: Double = 0.035) {
        let count = Int(max(0.03, decay * 5) * sampleRate)
        var index = ((Int(start * sampleRate) % loopLength) + loopLength) % loopLength
        var previous = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let noise = rng.signed()
            let high = noise - previous
            previous = noise
            let envelope = exp(-t / decay) * min(1, t / 0.001)
            buffer[index] += high * envelope * amplitude * 0.6
            index += 1
            if index == loopLength { index = 0 }
        }
    }

    private mutating func addVinyl(amplitude: Double) {
        var hiss = 0.0
        for index in 0..<loopLength {
            let noise = rng.signed()
            hiss += 0.08 * (noise - hiss)
            var value = hiss * amplitude
            if rng.unit() < 0.00035 {
                value += noise * amplitude * 6
            }
            buffer[index] += value
        }
    }

    mutating func render() -> [Double] {
        switch kind {
        case .study: composeStudy()
        case .coding: composeCoding()
        case .work: composeWork()
        case .cleaning: composeCleaning()
        case .piano: composePiano()
        default: break
        }
        // Gentle saturation keeps dense passages from clipping while matching ambient loudness.
        for index in buffer.indices {
            buffer[index] = tanh(buffer[index] * 1.7) * 0.88
        }
        return buffer
    }

    private mutating func composeStudy() {
        let beat = 60.0 / 68.0
        let chords = [
            [53, 57, 60, 64],  // Fmaj7
            [48, 52, 55, 59],  // Cmaj7
            [50, 53, 57, 60],  // Dm7
            [45, 52, 55, 60],  // Am7
        ]
        let arp = [0, 1, 2, 3, 2, 1, 2, 3]
        for bar in 0..<4 {
            let barStart = Double(bar) * 4 * beat
            let chord = chords[bar % chords.count]
            addPad(chord: chord, start: barStart, duration: 4 * beat, amplitude: 0.036)
            addBass(midi: chord[0] - 12, start: barStart, duration: 3.4 * beat, amplitude: 0.11, decay: 0.7)
            for step in 0..<8 {
                let note = chord[arp[step]] + 12
                addPluck(
                    midi: note,
                    start: barStart + Double(step) * 0.5 * beat,
                    amplitude: step % 2 == 0 ? 0.095 : 0.07,
                    decay: 2.4,
                    duration: 1.5 * beat
                )
            }
            // A quiet high bell at the end of each phrase.
            addPluck(
                midi: chord[2] + 24,
                start: barStart + 3.5 * beat,
                amplitude: 0.035,
                decay: 2.2,
                duration: 2.2 * beat,
                bright: true
            )
        }
    }

    private mutating func composeCoding() {
        let beat = 60.0 / 84.0
        let chords = [
            [57, 60, 64, 67],  // Am7
            [53, 57, 60, 64],  // Fmaj7
            [48, 52, 55, 59],  // Cmaj7
            [55, 59, 62, 65],  // G7
        ]
        for bar in 0..<4 {
            let barStart = Double(bar) * 4 * beat
            let chord = chords[bar % chords.count]
            // Rhodes-like chord stabs.
            for note in chord {
                addTone(
                    midi: note,
                    start: barStart,
                    duration: 3.3 * beat,
                    amplitude: 0.062,
                    attack: 0.01,
                    decay: 0.7,
                    release: 0.4,
                    harmonics: [(1, 1), (2, 0.3), (3, 0.08)]
                )
                addTone(
                    midi: note,
                    start: barStart + 2.5 * beat,
                    duration: 1.4 * beat,
                    amplitude: 0.04,
                    attack: 0.01,
                    decay: 0.9,
                    release: 0.3,
                    harmonics: [(1, 1), (2, 0.25)]
                )
            }
            // Warm bass line.
            let root = chord[0] - 12
            for (offset, length, delta) in [(0.0, 0.8, 0), (1.0, 0.5, 0), (1.5, 0.6, 7), (2.5, 0.8, 0), (3.5, 0.4, 0)] {
                addBass(midi: root + delta, start: barStart + offset * beat, duration: length * beat, amplitude: 0.125, decay: 2.5)
            }
            // Lazy lo-fi drums.
            addKick(start: barStart, amplitude: 0.20)
            addKick(start: barStart + 1.75 * beat, amplitude: 0.15)
            addKick(start: barStart + 2.5 * beat, amplitude: 0.17)
            addSnare(start: barStart + 1 * beat, amplitude: 0.06)
            addSnare(start: barStart + 3 * beat, amplitude: 0.07)
            let swing = 0.07 * beat
            for step in 0..<8 {
                let offset = Double(step) * 0.5 * beat + (step % 2 == 1 ? swing : 0)
                addHat(start: barStart + offset, amplitude: step % 4 == 3 ? 0.05 : 0.033, decay: 0.03)
            }
            addVinyl(amplitude: 0.018)
        }
    }

    private mutating func composeWork() {
        let beat = 60.0 / 100.0
        let chords = [
            [48, 52, 55, 60],  // C
            [43, 55, 59, 62],  // G
            [45, 57, 60, 64],  // Am
            [41, 53, 57, 60],  // F
        ]
        let arp = [0, 2, 1, 3, 2, 1, 3, 2]
        for bar in 0..<4 {
            let barStart = Double(bar) * 4 * beat
            let chord = chords[bar % chords.count]
            addPad(chord: chord, start: barStart, duration: 4 * beat, amplitude: 0.028)
            for step in 0..<8 {
                let note = chord[arp[step]] + 12
                addPluck(
                    midi: note,
                    start: barStart + Double(step) * 0.5 * beat,
                    amplitude: 0.075,
                    decay: 5.2,
                    duration: 0.75 * beat,
                    bright: true
                )
            }
            let root = chord[0] - 12
            for step in 0..<8 {
                addBass(
                    midi: root + (step == 3 || step == 7 ? 7 : 0),
                    start: barStart + Double(step) * 0.5 * beat,
                    duration: 0.42 * beat,
                    amplitude: 0.10,
                    decay: 4.2
                )
            }
            addKick(start: barStart, amplitude: 0.20)
            addKick(start: barStart + 2 * beat, amplitude: 0.18)
            addClap(start: barStart + 1 * beat, amplitude: 0.055)
            addClap(start: barStart + 3 * beat, amplitude: 0.06)
            for step in 0..<8 {
                addHat(start: barStart + (Double(step) + 0.5) * 0.5 * beat, amplitude: 0.024, decay: 0.024)
            }
        }
    }

    private mutating func composeCleaning() {
        let beat = 60.0 / 118.0
        let chords = [
            [48, 52, 55],  // C
            [45, 48, 52],  // Am
            [41, 45, 48],  // F
            [43, 47, 50],  // G
            [48, 52, 55],  // C
            [45, 48, 52],  // Am
            [41, 45, 48],  // F
            [43, 47, 50],  // G
        ]
        let melody = [0, 1, 2, 1, 2, 0, 2, 1]
        for bar in 0..<8 {
            let barStart = Double(bar) * 4 * beat
            let chord = chords[bar % chords.count]
            // Bright offbeat chord stabs.
            for step in 0..<4 {
                for note in chord {
                    addPluck(
                        midi: note + 12,
                        start: barStart + (Double(step) + 0.5) * beat,
                        amplitude: 0.044,
                        decay: 7.5,
                        duration: 0.45 * beat,
                        bright: true
                    )
                }
            }
            // Simple hooky melody on eighths.
            for step in 0..<8 {
                let note = chord[melody[step]] + 24
                if step % 2 == 0 || bar % 2 == 1 {
                    addPluck(
                        midi: note,
                        start: barStart + Double(step) * 0.5 * beat,
                        amplitude: 0.06,
                        decay: 5.5,
                        duration: 0.6 * beat,
                        bright: true
                    )
                }
            }
            // Bouncy bass.
            let root = chord[0] - 12
            let bassNotes = [root, root, root + 12, root, root, root, root + 7, root + 12]
            for step in 0..<8 {
                addBass(
                    midi: bassNotes[step],
                    start: barStart + Double(step) * 0.5 * beat,
                    duration: 0.42 * beat,
                    amplitude: 0.12,
                    decay: 4.5
                )
            }
            // Upbeat drums.
            for step in 0..<4 {
                addKick(start: barStart + Double(step) * beat, amplitude: 0.19)
            }
            addClap(start: barStart + 1 * beat, amplitude: 0.065)
            addClap(start: barStart + 3 * beat, amplitude: 0.07)
            for step in 0..<8 {
                addHat(start: barStart + Double(step) * 0.5 * beat, amplitude: 0.03, decay: 0.026)
                addHat(start: barStart + (Double(step) + 0.5) * 0.5 * beat, amplitude: 0.038, decay: 0.07)
            }
        }
    }

    private mutating func composePiano() {
        let beat = 60.0 / 64.0
        let chords = [
            [48, 52, 55, 59],  // Cmaj7
            [45, 48, 52, 55],  // Am7
            [41, 45, 48, 52],  // Fmaj7
            [43, 47, 50, 52],  // G
        ]
        let arp = [0, 1, 2, 3, 2, 1, 3, 2]
        for bar in 0..<4 {
            let barStart = Double(bar) * 4 * beat
            let chord = chords[bar % chords.count]
            addPad(chord: chord, start: barStart, duration: 4 * beat, amplitude: 0.02)
            addBass(midi: chord[0] - 12, start: barStart, duration: 3.6 * beat, amplitude: 0.085, decay: 0.4)
            for step in 0..<8 {
                let note = chord[arp[step]] + 12
                addPluck(
                    midi: note,
                    start: barStart + Double(step) * 0.5 * beat,
                    amplitude: step % 4 == 0 ? 0.085 : 0.062,
                    decay: 2.1,
                    duration: 1.7 * beat
                )
            }
            addPluck(
                midi: chord[2] + 24,
                start: barStart + 2.5 * beat,
                amplitude: 0.03,
                decay: 1.8,
                duration: 2.4 * beat,
                bright: true
            )
        }
    }
}

public enum SoundWAV {
    // Limit in-memory PCM payloads to 20 MB.
    private static let maximumSampleCount = 10_000_000

    /// Encodes mono 16-bit PCM. Returns empty data for invalid or oversized clips.
    public static func make(
        kind: SoundKind,
        seconds: Double? = nil,
        sampleRate: Int = 44_100,
        seed: UInt64 = 7
    ) -> Data {
        let duration = seconds ?? kind.loopSeconds
        guard duration.isFinite, duration > 0,
            let rate = UInt32(exactly: sampleRate), rate > 0, rate <= UInt32.max / 2
        else {
            return Data()
        }
        let requestedSamples = duration * Double(rate)
        guard requestedSamples <= Double(maximumSampleCount) else { return Data() }
        let sampleCount = max(1, Int(requestedSamples))

        var samples: [Double]
        if kind.isMusic {
            var renderer = MusicRenderer(
                kind: kind,
                sampleRate: Double(rate),
                loopLength: sampleCount,
                seed: seed
            )
            samples = renderer.render()
        } else {
            var generator = AmbientRenderer(kind: kind, sampleRate: Double(rate), seed: seed)
            samples = [Double](repeating: 0, count: sampleCount)
            for index in 0..<sampleCount {
                samples[index] = generator.nextSample()
            }
            // Micro-fades hide the loop point for random textures.
            let fade = min(sampleCount / 8, max(1, Int(0.008 * Double(rate))))
            if fade > 0 && sampleCount > fade * 2 {
                for index in 0..<fade {
                    let gain = Double(index) / Double(fade)
                    samples[index] *= gain
                    samples[sampleCount - 1 - index] *= gain
                }
            }
        }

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

        for sample in samples {
            let scaled = Int(max(-1, min(1, sample)) * 32_767 * 0.85)
            appendLittleEndian(Int16(scaled))
        }
        return data
    }
}
