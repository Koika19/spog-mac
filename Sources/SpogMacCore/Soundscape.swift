import Foundation

/// Every sound bundled into Spog's offline atmosphere engine.
/// Ambient kinds are stereo filtered-noise soundscapes with long seamless loops;
/// music kinds are short procedurally composed stereo loops rendered on device.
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

    /// Loop length in seconds. Ambient beds use long loops with a crossfaded seam
    /// so the repeat is practically inaudible.
    public var loopSeconds: Double {
        switch self {
        case .white, .pink, .brown:
            return 24
        case .rain, .ocean, .wind, .forest, .fire, .stream, .night, .cafe:
            return 24
        case .study:
            return 32 * 60 / 68
        case .coding:
            return 32 * 60 / 84
        case .work:
            return 32 * 60 / 100
        case .cleaning:
            return 32 * 60 / 118
        case .piano:
            return 32 * 60 / 64
        }
    }

    /// Relative loudness target used when normalising the finished loop.
    var targetRMS: Double {
        switch self {
        case .white, .pink, .brown:
            return 0.115
        default:
            return 0.135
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

    mutating func range(_ low: Double, _ high: Double) -> Double {
        low + (high - low) * unit()
    }
}

// MARK: - Ambient channel

private func soundCoeff(_ cutoff: Double, _ sr: Double) -> Double {
    let clamped = min(max(cutoff, 5), sr * 0.45)
    return 1 - exp(-2 * Double.pi * clamped / sr)
}

private func lpFilter(_ input: Double, _ cutoff: Double, _ sr: Double, _ state: inout Double) -> Double {
    state += soundCoeff(cutoff, sr) * (input - state)
    return state
}

private func hpFilter(_ input: Double, _ cutoff: Double, _ sr: Double, _ state: inout Double) -> Double {
    state += soundCoeff(cutoff, sr) * (input - state)
    return input - state
}

private func bpFilter(_ input: Double, _ cutoff: Double, _ damping: Double, _ sr: Double, _ low: inout Double, _ band: inout Double) -> Double {
    let f = 2 * sin(Double.pi * min(max(cutoff, 20), sr * 0.22) / sr)
    let high = input - low - damping * band
    band += f * high
    low += f * band
    return band
}

/// One channel of an ambient soundscape. Left and right channels get independent
/// noise generators and events, while slow envelopes are deterministic functions
/// of time so the stereo image stays coherent.
private struct AmbientChannel {
    let kind: SoundKind
    let sampleRate: Double
    var rng: SoundRandom
    var time: Double = 0

    // One-pole filter states.
    private var lpA = 0.0
    private var lpB = 0.0
    private var lpC = 0.0
    private var hpA = 0.0
    private var hpB = 0.0

    // Chamberlin state-variable filter states (two resonant bands).
    private var svfLowA = 0.0
    private var svfBandA = 0.0
    private var svfLowB = 0.0
    private var svfBandB = 0.0

    // Noise colour generators.
    private var pinkLow = 0.0
    private var pinkMid = 0.0
    private var pinkHigh = 0.0
    private var brown = 0.0

    // Short tonal pings (droplets, bubbles, clinks, chirps).
    private let voiceCount = 6
    private var voicePhase: [Double]
    private var voiceEnv: [Double]
    private var voiceInc: [Double]
    private var voiceDecay: [Double]
    private var voiceSweep: [Double]
    private var voiceCursor = 0

    // Short filtered noise bursts (patter, crackles, drops).
    private var burstEnv: [Double]
    private var burstDecay: [Double]
    private var burstPrev: [Double]
    private var burstLP: [Double]
    private var burstCursor = 0

    // Birdsong / event scheduler.
    private var eventStart = 0.0
    private var eventFrequency = 0.0
    private var eventDuration = 0.0
    private var eventPhase = 0.0
    private var eventSweep = 0.0
    private var eventNotesLeft = 0
    private var nextEvent = 1.0
    private var eventAmp = 0.07

    init(kind: SoundKind, sampleRate: Double, seed: UInt64) {
        self.kind = kind
        self.sampleRate = sampleRate
        self.rng = SoundRandom(seed: seed)
        self.voicePhase = Array(repeating: 0, count: 6)
        self.voiceEnv = Array(repeating: 0, count: 6)
        self.voiceInc = Array(repeating: 0, count: 6)
        self.voiceDecay = Array(repeating: 0.99, count: 6)
        self.voiceSweep = Array(repeating: 0, count: 6)
        self.burstEnv = Array(repeating: 0, count: 6)
        self.burstDecay = Array(repeating: 0.99, count: 6)
        self.burstPrev = Array(repeating: 0, count: 6)
        self.burstLP = Array(repeating: 0, count: 6)
        self.nextEvent = kind == .forest ? 1.2 + rng.unit() * 1.8 : 1.5 + rng.unit() * 2.5
    }

    private mutating func pink(_ white: Double) -> Double {
        pinkLow = 0.99765 * pinkLow + 0.0990460 * white
        pinkMid = 0.96300 * pinkMid + 0.2965164 * white
        pinkHigh = 0.57000 * pinkHigh + 1.0526913 * white
        return (pinkLow + pinkMid + pinkHigh + 0.1848 * white) * 0.18
    }

    private mutating func triggerPing(amplitude: Double, frequency: Double, decaySeconds: Double, sweep: Double = 0) {
        let i = voiceCursor
        voicePhase[i] = 0
        voiceEnv[i] = amplitude
        voiceInc[i] = 2 * Double.pi * frequency / sampleRate
        voiceDecay[i] = exp(-1 / (max(decaySeconds, 0.001) * sampleRate))
        voiceSweep[i] = sweep
        voiceCursor = (voiceCursor + 1) % voiceCount
    }

    private mutating func pings() -> Double {
        var sum = 0.0
        for i in 0..<voiceCount where voiceEnv[i] > 0.0002 {
            let env = voiceEnv[i]
            voicePhase[i] += voiceInc[i] * (1 + voiceSweep[i] * env)
            sum += sin(voicePhase[i]) * env
            voiceEnv[i] = env * voiceDecay[i]
        }
        return sum
    }

    private mutating func triggerBurst(amplitude: Double, decaySeconds: Double, cutoff: Double) {
        let i = burstCursor
        burstEnv[i] = amplitude
        burstDecay[i] = exp(-1 / (max(decaySeconds, 0.0005) * sampleRate))
        burstLP[i] = cutoff
        burstPrev[i] = 0
        burstCursor = (burstCursor + 1) % voiceCount
    }

    private mutating func bursts(_ white: Double) -> Double {
        var sum = 0.0
        for i in 0..<voiceCount where burstEnv[i] > 0.0002 {
            let env = burstEnv[i]
            // High-passed noise burst: removes rumble and leaves a crisp tick.
            let a = soundCoeff(burstLP[i], sampleRate)
            let prev = burstPrev[i]
            let hp = white - prev
            burstPrev[i] = prev + a * (white - prev)
            sum += hp * env
            burstEnv[i] = env * burstDecay[i]
        }
        return sum * 0.7
    }

    mutating func nextSample() -> Double {
        time += 1 / sampleRate
        let white = rng.signed()
        let value: Double

        switch kind {
        case .white:
            // Band-limited white noise: softer on the ears than raw full-band hiss.
            let a = lpFilter(white, 9000, sampleRate, &lpA)
            let b = lpFilter(a, 45, sampleRate, &lpB)
            value = (a - b) * 0.7

        case .pink:
            let p = pink(white)
            let clean = hpFilter(p, 28, sampleRate, &hpA)
            value = clean * 1.5

        case .brown:
            brown = (brown + 0.02 * white) / 1.02
            let clean = hpFilter(brown, 22, sampleRate, &hpA)
            value = clean * 3.2

        case .rain:
            // Low rumble of rain on the roof.
            let rumble = lpFilter(white, 320, sampleRate, &lpA)
            // Mid wash of rain on leaves and windows.
            let wash = lpFilter(white, 1700, sampleRate, &lpB) - lpFilter(white, 280, sampleRate, &lpC)
            // High hiss of fine droplets.
            let hiss = hpFilter(white, 4200, sampleRate, &hpA)
            // Slow swell, periodic over the 24 s loop.
            let breathe = 0.86
                + 0.09 * sin(2 * Double.pi * time * 2 / 24)
                + 0.05 * sin(2 * Double.pi * time * 5 / 24 + 0.7)
            if rng.unit() < 44 / sampleRate {
                let freq = rng.range(900, 3600)
                let decay = rng.range(0.003, 0.011)
                triggerPing(amplitude: rng.range(0.010, 0.032), frequency: freq, decaySeconds: decay)
                triggerBurst(amplitude: rng.range(0.02, 0.06), decaySeconds: decay, cutoff: rng.range(2500, 6500))
            }
            if rng.unit() < 0.9 / sampleRate {
                triggerPing(
                    amplitude: rng.range(0.03, 0.06),
                    frequency: rng.range(480, 900),
                    decaySeconds: rng.range(0.03, 0.07),
                    sweep: -0.35
                )
            }
            value = (rumble * 0.75 + wash * 1.15) * breathe + hiss * 0.11 * breathe + bursts(white) + pings()

        case .ocean:
            // Two swell rhythms that divide the loop evenly (8 s and 12 s).
            let waveA = 0.5 + 0.5 * sin(2 * Double.pi * time / 8 - Double.pi / 2)
            let waveB = 0.5 + 0.5 * sin(2 * Double.pi * time / 12 + 1.2)
            let swell = pow(waveA, 2.1) * 0.72 + 0.28 * waveB
            let foamEnv = pow(swell, 2.6)
            let low = lpFilter(white, 380, sampleRate, &lpA)
            let body = bpFilter(white, 520, 0.65, sampleRate, &svfLowA, &svfBandA)
            let foam = hpFilter(white, 2400, sampleRate, &hpA)
            let deep = bpFilter(white, 140, 0.8, sampleRate, &svfLowB, &svfBandB)
            value = low * (0.28 + 0.5 * swell)
                + body * (0.16 + 0.42 * swell)
                + foam * (0.04 + 0.32 * foamEnv)
                + deep * 0.35
                + lpFilter(white, 90, sampleRate, &lpB) * 0.3

        case .wind:
            // Gusting wind: resonant bands whose centre moves with the gust.
            let lfoA = 0.5 + 0.5 * sin(2 * Double.pi * time / 12 + 0.6 * sin(2 * Double.pi * time / 24))
            let lfoB = 0.5 + 0.5 * sin(2 * Double.pi * time / 8 + 1.4)
            let gust = 0.62 * lfoA + 0.38 * lfoB
            let lowBand = bpFilter(white, 220 + 380 * gust, 0.55, sampleRate, &svfLowA, &svfBandA)
            let airBand = bpFilter(white, 650 + 1200 * gust, 1.1, sampleRate, &svfLowB, &svfBandB)
            let rumble = lpFilter(white, 130, sampleRate, &lpA)
            let whistle = bpFilter(white, 1800 + 900 * lfoA, 0.22, sampleRate, &svfLowA, &svfBandA)
            let envelope = 0.28 + 0.72 * pow(gust, 1.6)
            value = (lowBand * 0.55 + airBand * 0.32 + rumble * 0.4) * envelope + whistle * 0.06 * pow(gust, 3)

        case .forest:
            // Soft breeze and leaf rustle.
            let breeze = 0.6 + 0.25 * sin(2 * Double.pi * time / 24) + 0.15 * sin(2 * Double.pi * time * 3 / 24 + 1.1)
            let lowWind = lpFilter(white, 520, sampleRate, &lpA)
            let leaves = bpFilter(white, 3600, 0.8, sampleRate, &svfLowA, &svfBandA)
            let flutter = 0.55 + 0.25 * sin(2 * Double.pi * time * 7 / 24) + 0.2 * sin(2 * Double.pi * time * 11 / 24 + 0.4)
            let bird = updateBird()
            value = lowWind * 0.55 * breeze + leaves * 0.11 * breeze * (0.5 + 0.5 * flutter) + bird

        case .fire:
            // Warm low body of the flames.
            brown = (brown + 0.028 * white) / 1.028
            let low = lpFilter(brown, 240, sampleRate, &lpA)
            let mid = lpFilter(white, 520, sampleRate, &lpB)
            let shimmer = 0.8 + 0.12 * sin(2 * Double.pi * time * 3 / 24) + 0.08 * sin(2 * Double.pi * time * 8 / 24 + 0.9)
            if rng.unit() < 5.5 / sampleRate {
                let loud = rng.unit() < 0.12
                triggerBurst(
                    amplitude: loud ? rng.range(0.14, 0.26) : rng.range(0.035, 0.11),
                    decaySeconds: loud ? rng.range(0.012, 0.03) : rng.range(0.002, 0.012),
                    cutoff: rng.range(1800, 6000)
                )
            }
            // Occasional soft pop.
            if rng.unit() < 0.5 / sampleRate {
                triggerPing(amplitude: rng.range(0.02, 0.045), frequency: rng.range(180, 420), decaySeconds: 0.03, sweep: -0.5)
            }
            value = (low * 2.6 + mid * 0.32) * shimmer + bursts(white) + pings()

        case .stream:
            // Two babbling bands with fast rippling modulation.
            let bandA = bpFilter(white, 780, 0.75, sampleRate, &svfLowA, &svfBandA)
            let bandB = bpFilter(white, 2300, 0.9, sampleRate, &svfLowB, &svfBandB)
            let ripple = 0.62
                + 0.18 * sin(2 * Double.pi * time * 3 / 24 + 0.4 * sin(2 * Double.pi * time * 1 / 24))
                + 0.12 * sin(2 * Double.pi * time * 5 / 24 + 1.3)
                + 0.08 * sin(2 * Double.pi * time * 7 / 24 + 2.4)
            let trickle = hpFilter(white, 3800, sampleRate, &hpA)
            if rng.unit() < 18 / sampleRate {
                // Rising tiny chirps read as water bubbles.
                triggerPing(
                    amplitude: rng.range(0.018, 0.05),
                    frequency: rng.range(320, 860),
                    decaySeconds: rng.range(0.012, 0.04),
                    sweep: rng.range(0.25, 0.7)
                )
                triggerBurst(
                    amplitude: rng.range(0.02, 0.055),
                    decaySeconds: rng.range(0.004, 0.012),
                    cutoff: rng.range(1400, 3800)
                )
            }
            value = (bandA * 0.5 + bandB * 0.3) * (0.72 + 0.38 * ripple) + trickle * 0.12 + pings() * 1.1 + bursts(white) * 0.8

        case .night:
            // Quiet night air.
            brown = (brown + 0.012 * white) / 1.012
            let low = lpFilter(brown, 220, sampleRate, &lpA)
            let air = lpFilter(white, 480, sampleRate, &lpB)
            let breeze = 0.7 + 0.18 * sin(2 * Double.pi * time / 24) + 0.12 * sin(2 * Double.pi * time * 2 / 24 + 1.0)
            // Crickets: fast pulses grouped into chirps, all periodic over the loop.
            let pulse = pow(0.5 + 0.5 * sin(2 * Double.pi * time * 24), 3)
            let chirpA = pow(max(0, sin(2 * Double.pi * time * 1.5 / 1)), 2)
            let chirpB = pow(max(0, sin(2 * Double.pi * time * 1.25 / 1 + 2.1)), 2)
            let cricketA = sin(2 * Double.pi * (4150 * time + 12 * sin(2 * Double.pi * time * 0.5))) * pulse * chirpA
            let cricketB = sin(2 * Double.pi * 4480 * time + 1.3) * pow(0.5 + 0.5 * sin(2 * Double.pi * time * 19 + 0.7), 3) * chirpB
            value = (low * 1.9 + air * 0.34) * breeze + (cricketA + cricketB * 0.7) * 0.022

        case .cafe:
            // Warm room tone: soft murmur with voices rising and falling.
            let murmurLow = lpFilter(white, 700, sampleRate, &lpA)
            let murmurMid = bpFilter(white, 1250, 1.25, sampleRate, &svfLowA, &svfBandA)
            let chatter = 0.68
                + 0.14 * sin(2 * Double.pi * time * 3 / 24 + 0.2)
                + 0.10 * sin(2 * Double.pi * time * 5 / 24 + 1.4)
                + 0.08 * sin(2 * Double.pi * time * 8 / 24 + 2.6)
            let warmth = lpFilter(brown, 180, sampleRate, &lpB)
            brown = (brown + 0.015 * white) / 1.015
            let clink = updateClink()
            value = (murmurLow * 0.42 + murmurMid * 0.34) * chatter + warmth * 2.2 + clink

        default:
            value = white * 0.3
        }

        return max(-2.5, min(2.5, value))
    }

    private mutating func updateBird() -> Double {
        if eventNotesLeft > 0 {
            let elapsed = time - eventStart
            if elapsed < eventDuration {
                let progress = elapsed / eventDuration
                // Gentle pitch arc within a syllable: up-then-down or rising.
                let contour = 1 + eventSweep * (progress - 0.5)
                let vibrato = 1 + 0.01 * sin(elapsed * 2 * Double.pi * 26)
                eventPhase += 2 * Double.pi * eventFrequency * contour * vibrato / sampleRate
                let envelope = pow(sin(Double.pi * progress), 1.4)
                return (sin(eventPhase) + 0.16 * sin(eventPhase * 2)) * envelope * eventAmp
            }
            eventNotesLeft -= 1
            if eventNotesLeft > 0 {
                eventStart = time + rng.range(0.035, 0.075)
                eventDuration = rng.range(0.05, 0.11)
                eventFrequency = rng.range(2200, 3900)
                eventSweep = rng.range(-0.35, 0.35)
                eventPhase = 0
            } else {
                nextEvent = time + rng.range(1.8, 5.5)
            }
        } else if time >= nextEvent {
            eventNotesLeft = 2 + Int(rng.unit() * 3.2)
            eventStart = time
            eventDuration = rng.range(0.07, 0.13)
            eventFrequency = rng.range(2300, 3800)
            eventSweep = rng.range(-0.25, 0.35)
            eventAmp = rng.range(0.035, 0.07)
            eventPhase = 0
        }
        return 0
    }

    private mutating func updateClink() -> Double {
        if eventNotesLeft > 0 {
            let elapsed = time - eventStart
            if elapsed < eventDuration {
                eventPhase += voiceInc[0]
                let envelope = exp(-elapsed * 11)
                return (sin(eventPhase) + 0.4 * sin(eventPhase * 2.71) * exp(-elapsed * 15)) * envelope * voiceEnv[0]
            }
            eventNotesLeft = 0
            nextEvent = time + rng.range(2.2, 6.0)
        } else if time >= nextEvent {
            eventNotesLeft = 1
            eventStart = time
            eventDuration = 0.6
            eventPhase = 0
            voiceInc[0] = 2 * Double.pi * rng.range(1500, 3400) / sampleRate
            voiceEnv[0] = rng.range(0.014, 0.03)
        }
        return 0
    }
}

// MARK: - Music renderer

/// Procedural stereo music loops composed into circular buffers, so notes that cross
/// the loop boundary wrap around and the track repeats without a seam. A light
/// Schroeder reverb and a soft low-pass take the digital edge off the synth voices.
private struct MusicRenderer {
    let kind: SoundKind
    let sampleRate: Double
    let loopLength: Int
    var rng: SoundRandom
    var left: [Double]
    var right: [Double]

    init(kind: SoundKind, sampleRate: Double, loopLength: Int, seed: UInt64) {
        self.kind = kind
        self.sampleRate = sampleRate
        self.loopLength = loopLength
        self.rng = SoundRandom(seed: seed &+ 17)
        self.left = Array(repeating: 0, count: loopLength)
        self.right = Array(repeating: 0, count: loopLength)
    }

    private static func frequency(midi: Int) -> Double {
        440 * pow(2, Double(midi - 69) / 12)
    }

    private static func panGains(_ pan: Double) -> (Double, Double) {
        let angle = (min(max(pan, -1), 1) + 1) * Double.pi / 4
        return (cos(angle), sin(angle))
    }

    private mutating func addStereo(at index: Int, value: Double, pan: Double) {
        let (gl, gr) = MusicRenderer.panGains(pan)
        left[index] += value * gl
        right[index] += value * gr
    }

    private mutating func addTone(
        midi: Int,
        start: Double,
        duration: Double,
        amplitude: Double,
        attack: Double = 0.008,
        decay: Double = 0,
        release: Double = 0.08,
        harmonics: [(Double, Double)] = [(1, 1)],
        pan: Double = 0
    ) {
        addFrequencyTone(
            frequency: MusicRenderer.frequency(midi: midi),
            start: start,
            duration: duration,
            amplitude: amplitude,
            attack: attack,
            decay: decay,
            release: release,
            harmonics: harmonics,
            pan: pan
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
        harmonics: [(Double, Double)] = [(1, 1)],
        pan: Double = 0
    ) {
        guard frequency > 0, duration > 0, amplitude != 0 else { return }
        let startIndex = Int(start * sampleRate)
        let count = max(2, Int(duration * sampleRate))
        let cycles = 2 * Double.pi * frequency / sampleRate
        var index = ((startIndex % loopLength) + loopLength) % loopLength
        let (gl, gr) = MusicRenderer.panGains(pan)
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
                if decay > 0 && t > attack && t < duration - release {
                    break
                }
            }
            var value = 0.0
            for (multiple, weight) in harmonics {
                value += sin(cycles * multiple * Double(sampleIndex)) * weight
            }
            let sample = value * envelope * amplitude
            left[index] += sample * gl
            right[index] += sample * gr
            index += 1
            if index == loopLength { index = 0 }
        }
    }

    private mutating func addPad(chord: [Int], start: Double, duration: Double, amplitude: Double) {
        for (offset, note) in chord.enumerated() {
            let detune = offset % 2 == 0 ? 1.0022 : 0.9978
            let frequency = MusicRenderer.frequency(midi: note) * detune
            let pan = Double(offset % 2 == 0 ? -1 : 1) * 0.55
            addFrequencyTone(
                frequency: frequency,
                start: start,
                duration: duration,
                amplitude: amplitude,
                attack: min(1.1, duration * 0.32),
                release: min(1.4, duration * 0.38),
                harmonics: [(1, 1), (2, 0.18)],
                pan: pan
            )
        }
    }

    private mutating func addPluck(
        midi: Int,
        start: Double,
        amplitude: Double,
        decay: Double,
        duration: Double = 1.4,
        bright: Bool = false,
        pan: Double = 0
    ) {
        let harmonics: [(Double, Double)] = bright
            ? [(1, 1), (2, 0.34), (3, 0.14), (4, 0.05)]
            : [(1, 1), (2, 0.24), (3, 0.08)]
        addTone(
            midi: midi,
            start: start,
            duration: duration,
            amplitude: amplitude,
            attack: 0.006,
            decay: decay,
            release: min(0.3, duration * 0.35),
            harmonics: harmonics,
            pan: pan
        )
    }

    private mutating func addBass(midi: Int, start: Double, duration: Double, amplitude: Double, decay: Double = 2) {
        addTone(
            midi: midi,
            start: start,
            duration: duration,
            amplitude: amplitude,
            attack: 0.008,
            decay: decay,
            release: min(0.14, duration * 0.3),
            harmonics: [(1, 1), (2, 0.14), (3, 0.04)]
        )
    }

    private mutating func addKick(start: Double, amplitude: Double) {
        let count = Int(0.32 * sampleRate)
        var index = ((Int(start * sampleRate) % loopLength) + loopLength) % loopLength
        var phase = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let frequency = 46 + 90 * exp(-t * 32)
            phase += 2 * Double.pi * frequency / sampleRate
            let envelope = exp(-t * 12) * min(1, t / 0.0025)
            addStereo(at: index, value: sin(phase) * envelope * amplitude * 0.85, pan: 0)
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
            let high = noise - previous * 0.68
            previous = noise
            let envelope = exp(-t * 22)
            let body = sin(2 * Double.pi * 180 * t) * exp(-t * 30) * 0.4
            addStereo(at: index, value: (high * 0.55 + body) * envelope * amplitude, pan: 0.04)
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
            let high = noise - previous * 0.55
            previous = noise
            let bursts = exp(-pow((t - 0.012) / 0.004, 2)) + exp(-pow((t - 0.026) / 0.005, 2))
            let envelope = max(exp(-t * 20), bursts * 0.9) * min(1, t / 0.001)
            addStereo(at: index, value: high * envelope * amplitude * 0.9, pan: -0.06)
            index += 1
            if index == loopLength { index = 0 }
        }
    }

    private mutating func addHat(start: Double, amplitude: Double, decay: Double = 0.035) {
        let count = Int(max(0.03, decay * 5) * sampleRate)
        var index = ((Int(start * sampleRate) % loopLength) + loopLength) % loopLength
        var previous = 0.0
        let pan = rng.range(-0.35, 0.35)
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let noise = rng.signed()
            let high = noise - previous
            previous = noise
            let envelope = exp(-t / decay) * min(1, t / 0.001)
            addStereo(at: index, value: high * envelope * amplitude * 0.42, pan: pan)
            index += 1
            if index == loopLength { index = 0 }
        }
    }

    private mutating func addVinyl(amplitude: Double) {
        var hiss = 0.0
        var previous = 0.0
        for index in 0..<loopLength {
            let noise = rng.signed()
            hiss += 0.07 * (noise - hiss)
            let high = hiss - previous
            previous = hiss
            var value = high * amplitude * 0.7
            if rng.unit() < 0.0003 {
                value += noise * amplitude * 3.5
            }
            addStereo(at: index, value: value, pan: rng.range(-0.5, 0.5))
        }
    }

    private func reverbChannel(_ input: [Double], spread: Int) -> [Double] {
        guard loopLength > 64 else { return input }
        let scale = sampleRate / 44_100
        let combDelays = [1116, 1188, 1277, 1356].map { max(1, Int(Double($0 + spread) * scale)) }
        let allpassDelay = max(1, Int(Double(556 + spread) * scale))
        var combBuffers = combDelays.map { Array(repeating: 0.0, count: $0) }
        var combIndices = Array(repeating: 0, count: combDelays.count)
        var combFilters = Array(repeating: 0.0, count: combDelays.count)
        var allpassBuffer = Array(repeating: 0.0, count: allpassDelay)
        var allpassIndex = 0
        let feedback = 0.76
        let damping = 0.28
        var output = Array(repeating: 0.0, count: input.count)
        // Two passes let the circular reverb tail settle across the loop point.
        for pass in 0..<2 {
            for index in 0..<input.count {
                let dry = input[index]
                var wetSum = 0.0
                for comb in 0..<combDelays.count {
                    let delayed = combBuffers[comb][combIndices[comb]]
                    combFilters[comb] = delayed * (1 - damping) + combFilters[comb] * damping
                    combBuffers[comb][combIndices[comb]] = dry + combFilters[comb] * feedback
                    combIndices[comb] += 1
                    if combIndices[comb] >= combDelays[comb] { combIndices[comb] = 0 }
                    wetSum += delayed
                }
                wetSum /= Double(combDelays.count)
                let apOut = allpassBuffer[allpassIndex]
                let y = -wetSum + apOut
                allpassBuffer[allpassIndex] = wetSum + apOut * 0.5
                allpassIndex += 1
                if allpassIndex >= allpassDelay { allpassIndex = 0 }
                if pass == 1 {
                    output[index] = dry * 0.82 + y * 0.42
                }
            }
        }
        return output
    }

    private func smoothed(_ input: [Double]) -> [Double] {
        let cutoff = min(9800, sampleRate * 0.42)
        let a = 1 - exp(-2 * Double.pi * cutoff / sampleRate)
        var state = 0.0
        var output = Array(repeating: 0.0, count: input.count)
        for index in input.indices {
            state += a * (input[index] - state)
            output[index] = state
        }
        return output
    }

    mutating func render() -> (left: [Double], right: [Double]) {
        switch kind {
        case .study: composeStudy()
        case .coding: composeCoding()
        case .work: composeWork()
        case .cleaning: composeCleaning()
        case .piano: composePiano()
        default: break
        }
        var l = reverbChannel(left, spread: 0)
        var r = reverbChannel(right, spread: 23)
        l = smoothed(l)
        r = smoothed(r)
        // Normalise the pair together so stereo balance is preserved.
        var sumSquares = 0.0
        for i in l.indices {
            sumSquares += l[i] * l[i] + r[i] * r[i]
        }
        let rms = sqrt(sumSquares / Double(max(l.count * 2, 1)))
        let target = 0.14
        let gain = rms > 0.000001 ? min(target / rms, 2.5) : 1
        var peak = 0.0
        for i in l.indices {
            l[i] *= gain
            r[i] *= gain
            peak = max(peak, abs(l[i]), abs(r[i]))
        }
        if peak > 0.9 {
            let squash = 0.9 / peak
            for i in l.indices {
                l[i] *= squash
                r[i] *= squash
            }
        }
        return (l, r)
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
        for bar in 0..<8 {
            let barStart = Double(bar) * 4 * beat
            let chord = chords[bar % chords.count]
            addPad(chord: chord, start: barStart, duration: 4 * beat, amplitude: 0.032)
            addBass(midi: chord[0] - 12, start: barStart, duration: 3.4 * beat, amplitude: 0.10, decay: 0.7)
            for step in 0..<8 {
                let note = chord[arp[step]] + 12
                addPluck(
                    midi: note,
                    start: barStart + Double(step) * 0.5 * beat,
                    amplitude: step % 2 == 0 ? 0.082 : 0.06,
                    decay: 2.4,
                    duration: 1.5 * beat,
                    pan: (step % 2 == 0 ? -0.28 : 0.28)
                )
            }
            addPluck(
                midi: chord[2] + 24,
                start: barStart + 3.5 * beat,
                amplitude: 0.028,
                decay: 2.2,
                duration: 2.2 * beat,
                bright: true,
                pan: 0.45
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
        for bar in 0..<8 {
            let barStart = Double(bar) * 4 * beat
            let chord = chords[bar % chords.count]
            for note in chord {
                addTone(
                    midi: note,
                    start: barStart,
                    duration: 3.3 * beat,
                    amplitude: 0.052,
                    attack: 0.012,
                    decay: 0.7,
                    release: 0.4,
                    harmonics: [(1, 1), (2, 0.26), (3, 0.07)],
                    pan: rng.range(-0.2, 0.2)
                )
                addTone(
                    midi: note,
                    start: barStart + 2.5 * beat,
                    duration: 1.4 * beat,
                    amplitude: 0.032,
                    attack: 0.012,
                    decay: 0.9,
                    release: 0.3,
                    harmonics: [(1, 1), (2, 0.2)],
                    pan: rng.range(-0.2, 0.2)
                )
            }
            let root = chord[0] - 12
            for (offset, length, delta) in [(0.0, 0.8, 0), (1.0, 0.5, 0), (1.5, 0.6, 7), (2.5, 0.8, 0), (3.5, 0.4, 0)] {
                addBass(midi: root + delta, start: barStart + offset * beat, duration: length * beat, amplitude: 0.11, decay: 2.5)
            }
            addKick(start: barStart, amplitude: 0.19)
            addKick(start: barStart + 1.75 * beat, amplitude: 0.13)
            addKick(start: barStart + 2.5 * beat, amplitude: 0.15)
            addSnare(start: barStart + 1 * beat, amplitude: 0.05)
            addSnare(start: barStart + 3 * beat, amplitude: 0.06)
            let swing = 0.07 * beat
            for step in 0..<8 {
                let offset = Double(step) * 0.5 * beat + (step % 2 == 1 ? swing : 0)
                addHat(start: barStart + offset, amplitude: step % 4 == 3 ? 0.045 : 0.03, decay: 0.03)
            }
            addVinyl(amplitude: 0.014)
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
        for bar in 0..<8 {
            let barStart = Double(bar) * 4 * beat
            let chord = chords[bar % chords.count]
            addPad(chord: chord, start: barStart, duration: 4 * beat, amplitude: 0.026)
            for step in 0..<8 {
                let note = chord[arp[step]] + 12
                addPluck(
                    midi: note,
                    start: barStart + Double(step) * 0.5 * beat,
                    amplitude: 0.065,
                    decay: 5.2,
                    duration: 0.75 * beat,
                    bright: true,
                    pan: step % 2 == 0 ? -0.3 : 0.3
                )
            }
            let root = chord[0] - 12
            for step in 0..<8 {
                addBass(
                    midi: root + (step == 3 || step == 7 ? 7 : 0),
                    start: barStart + Double(step) * 0.5 * beat,
                    duration: 0.42 * beat,
                    amplitude: 0.09,
                    decay: 4.2
                )
            }
            addKick(start: barStart, amplitude: 0.19)
            addKick(start: barStart + 2 * beat, amplitude: 0.16)
            addClap(start: barStart + 1 * beat, amplitude: 0.045)
            addClap(start: barStart + 3 * beat, amplitude: 0.05)
            for step in 0..<8 {
                addHat(start: barStart + (Double(step) + 0.5) * 0.5 * beat, amplitude: 0.022, decay: 0.024)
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
            for step in 0..<4 {
                for (offset, note) in chord.enumerated() {
                    addPluck(
                        midi: note + 12,
                        start: barStart + (Double(step) + 0.5) * beat,
                        amplitude: 0.036,
                        decay: 7.5,
                        duration: 0.45 * beat,
                        bright: true,
                        pan: Double(offset - 1) * 0.25
                    )
                }
            }
            for step in 0..<8 {
                let note = chord[melody[step]] + 24
                if step % 2 == 0 || bar % 2 == 1 {
                    addPluck(
                        midi: note,
                        start: barStart + Double(step) * 0.5 * beat,
                        amplitude: 0.05,
                        decay: 5.5,
                        duration: 0.6 * beat,
                        bright: true,
                        pan: step % 2 == 0 ? -0.2 : 0.2
                    )
                }
            }
            let root = chord[0] - 12
            let bassNotes = [root, root, root + 12, root, root, root, root + 7, root + 12]
            for step in 0..<8 {
                addBass(
                    midi: bassNotes[step],
                    start: barStart + Double(step) * 0.5 * beat,
                    duration: 0.42 * beat,
                    amplitude: 0.105,
                    decay: 4.5
                )
            }
            for step in 0..<4 {
                addKick(start: barStart + Double(step) * beat, amplitude: 0.18)
            }
            addClap(start: barStart + 1 * beat, amplitude: 0.052)
            addClap(start: barStart + 3 * beat, amplitude: 0.056)
            for step in 0..<8 {
                addHat(start: barStart + Double(step) * 0.5 * beat, amplitude: 0.026, decay: 0.026)
                addHat(start: barStart + (Double(step) + 0.5) * 0.5 * beat, amplitude: 0.034, decay: 0.07)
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
        for bar in 0..<8 {
            let barStart = Double(bar) * 4 * beat
            let chord = chords[bar % chords.count]
            addPad(chord: chord, start: barStart, duration: 4 * beat, amplitude: 0.018)
            addBass(midi: chord[0] - 12, start: barStart, duration: 3.6 * beat, amplitude: 0.075, decay: 0.4)
            for step in 0..<8 {
                let note = chord[arp[step]] + 12
                addPluck(
                    midi: note,
                    start: barStart + Double(step) * 0.5 * beat,
                    amplitude: step % 4 == 0 ? 0.075 : 0.055,
                    decay: 2.1,
                    duration: 1.7 * beat,
                    pan: step % 2 == 0 ? -0.22 : 0.22
                )
            }
            addPluck(
                midi: chord[2] + 24,
                start: barStart + 2.5 * beat,
                amplitude: 0.026,
                decay: 1.8,
                duration: 2.4 * beat,
                bright: true,
                pan: 0.4
            )
        }
    }
}

// MARK: - WAV encoder

public enum SoundWAV {
    // Limit in-memory PCM payloads to 40 MB (stereo 16-bit).
    private static let maximumFrameCount = 10_000_000

    /// Encodes stereo 16-bit PCM WAV. Returns empty data for invalid or oversized clips.
    public static func make(
        kind: SoundKind,
        seconds: Double? = nil,
        sampleRate: Int = 44_100,
        seed: UInt64 = 7
    ) -> Data {
        let explicitSeconds = seconds
        let duration = seconds ?? kind.loopSeconds
        guard duration.isFinite, duration > 0,
            let rate = UInt32(exactly: sampleRate), rate > 0, rate <= UInt32.max / 4
        else {
            return Data()
        }
        let requestedFrames = duration * Double(rate)
        guard requestedFrames <= Double(maximumFrameCount) else { return Data() }
        let frameCount = max(1, Int(requestedFrames))

        var left: [Double]
        var right: [Double]

        if kind.isMusic {
            // Render notes circularly into the requested buffer, then add reverb and polish.
            var renderer = MusicRenderer(
                kind: kind,
                sampleRate: Double(rate),
                loopLength: frameCount,
                seed: seed
            )
            let rendered = renderer.render()
            left = rendered.left
            right = rendered.right
        } else {
            // Full loops get an extra tail that is crossfaded into the head, so the
            // loop boundary is continuous instead of fading to silence.
            let tail = explicitSeconds == nil ? min(Int(2.0 * Double(rate)), max(0, frameCount / 3)) : 0
            let totalFrames = frameCount + tail
            var channelL = AmbientChannel(kind: kind, sampleRate: Double(rate), seed: seed)
            var channelR = AmbientChannel(kind: kind, sampleRate: Double(rate), seed: seed &+ 0x9E37)
            var rawL = [Double](repeating: 0, count: totalFrames)
            var rawR = [Double](repeating: 0, count: totalFrames)
            for index in 0..<totalFrames {
                rawL[index] = channelL.nextSample()
                rawR[index] = channelR.nextSample()
            }
            left = Array(rawL[0..<frameCount])
            right = Array(rawR[0..<frameCount])
            if tail > 0 {
                for i in 0..<tail {
                    let progress = Double(i) / Double(tail)
                    let fadeIn = sin(progress * Double.pi / 2)
                    let fadeOut = cos(progress * Double.pi / 2)
                    left[i] = rawL[frameCount + i] * fadeOut + rawL[i] * fadeIn
                    right[i] = rawR[frameCount + i] * fadeOut + rawR[i] * fadeIn
                }
            }
            // Normalise loudness across sounds.
            var sumSquares = 0.0
            for i in 0..<frameCount {
                sumSquares += left[i] * left[i] + right[i] * right[i]
            }
            let rms = sqrt(sumSquares / Double(max(frameCount * 2, 1)))
            let gain = rms > 0.000001 ? kind.targetRMS / rms : 1
            var peak = 0.0
            for i in 0..<frameCount {
                let l = left[i] * gain
                let r = right[i] * gain
                left[i] = l
                right[i] = r
                peak = max(peak, abs(l), abs(r))
            }
            if peak > 0.92 {
                let squash = 0.92 / peak
                for i in 0..<frameCount {
                    left[i] *= squash
                    right[i] *= squash
                }
            }
        }

        let dataSize = UInt32(frameCount * 4)
        var data = Data(capacity: 44 + Int(dataSize))

        func appendLittleEndian<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: "RIFF".utf8)
        appendLittleEndian(36 + dataSize)
        data.append(contentsOf: "WAVEfmt ".utf8)
        appendLittleEndian(UInt32(16))
        appendLittleEndian(UInt16(1))  // PCM format
        appendLittleEndian(UInt16(2))  // Stereo
        appendLittleEndian(rate)
        appendLittleEndian(rate * 4)
        appendLittleEndian(UInt16(4))  // Bytes per frame
        appendLittleEndian(UInt16(16))  // Bits per sample
        data.append(contentsOf: "data".utf8)
        appendLittleEndian(dataSize)

        for index in 0..<frameCount {
            let l = Int(max(-1, min(1, left[index])) * 32_767 * 0.92)
            let r = Int(max(-1, min(1, right[index])) * 32_767 * 0.92)
            appendLittleEndian(Int16(l))
            appendLittleEndian(Int16(r))
        }
        return data
    }
}
