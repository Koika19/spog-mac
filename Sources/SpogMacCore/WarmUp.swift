import Foundation

/// Settings for a warm-up reminder that fires at a random interval inside a range.
public struct WarmUpSettings: Codable, Equatable {
    public var isEnabled: Bool
    public var minMinutes: Int
    public var maxMinutes: Int
    public var snoozeMinutes: Int

    public init(
        isEnabled: Bool = true,
        minMinutes: Int = 35,
        maxMinutes: Int = 70,
        snoozeMinutes: Int = 10
    ) {
        self.isEnabled = isEnabled
        self.minMinutes = minMinutes
        self.maxMinutes = maxMinutes
        self.snoozeMinutes = snoozeMinutes
    }

    public func clamped() -> WarmUpSettings {
        let minimum = min(max(minMinutes, 5), 240)
        let maximum = min(max(maxMinutes, minimum), 240)
        return WarmUpSettings(
            isEnabled: isEnabled,
            minMinutes: minimum,
            maxMinutes: maximum,
            snoozeMinutes: min(max(snoozeMinutes, 1), 60)
        )
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, minMinutes, maxMinutes, snoozeMinutes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            isEnabled: try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true,
            minMinutes: try container.decodeIfPresent(Int.self, forKey: .minMinutes) ?? 35,
            maxMinutes: try container.decodeIfPresent(Int.self, forKey: .maxMinutes) ?? 70,
            snoozeMinutes: try container.decodeIfPresent(Int.self, forKey: .snoozeMinutes) ?? 10
        )
    }
}

/// Counts down to the next warm-up reminder. The next interval is chosen randomly
/// inside `minMinutes...maxMinutes` every time a reminder is acknowledged or reset.
public struct WarmUpReminder: Equatable {
    public var settings: WarmUpSettings
    public private(set) var intervalSeconds: Int
    public private(set) var remainingSeconds: Int
    public private(set) var isDue: Bool
    public private(set) var isPaused: Bool

    public init(settings: WarmUpSettings = WarmUpSettings(), randomUnit: Double? = nil) {
        let clamped = settings.clamped()
        self.settings = clamped
        let seconds = Self.randomIntervalSeconds(for: clamped, unit: randomUnit ?? Double.random(in: 0..<1))
        self.intervalSeconds = seconds
        self.remainingSeconds = seconds
        self.isDue = false
        self.isPaused = false
    }

    /// Picks an interval in seconds from the configured minute range using a 0..<1 unit value.
    public static func randomIntervalSeconds(for settings: WarmUpSettings, unit: Double) -> Int {
        let clamped = settings.clamped()
        let clampedUnit = min(max(unit, 0), 1)
        let span = clamped.maxMinutes - clamped.minMinutes
        let extra = Int((Double(span) * clampedUnit).rounded(.down))
        let minutes = min(clamped.minMinutes + extra, clamped.maxMinutes)
        return max(minutes, 1) * 60
    }

    public var totalSeconds: Int {
        max(intervalSeconds, 1)
    }

    public var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        let elapsed = totalSeconds - remainingSeconds
        return min(max(Double(elapsed) / Double(totalSeconds), 0), 1)
    }

    /// Advances by one second while enabled, not paused, not due, and not in quiet hours.
    /// Returns true on the tick the reminder becomes due.
    @discardableResult
    public mutating func tick(at date: Date = Date(), isQuiet: Bool = false) -> Bool {
        guard settings.isEnabled, !isPaused, !isDue, !isQuiet else { return false }
        if remainingSeconds > 1 {
            remainingSeconds -= 1
            return false
        }
        remainingSeconds = 0
        isDue = true
        return true
    }

    public mutating func pause() {
        isPaused = true
    }

    public mutating func resume() {
        isPaused = false
    }

    /// Postpones the reminder for the configured snooze interval.
    public mutating func snooze() {
        isDue = false
        let seconds = settings.snoozeMinutes * 60
        intervalSeconds = seconds
        remainingSeconds = seconds
    }

    /// Acknowledges the reminder and schedules the next one at a fresh random interval.
    public mutating func dismiss(randomUnit: Double? = nil) {
        isDue = false
        let seconds = Self.randomIntervalSeconds(for: settings, unit: randomUnit ?? Double.random(in: 0..<1))
        intervalSeconds = seconds
        remainingSeconds = seconds
    }

    /// Resets to a fresh random interval and clears pause/due state.
    public mutating func reset(randomUnit: Double? = nil) {
        isDue = false
        isPaused = false
        let seconds = Self.randomIntervalSeconds(for: settings, unit: randomUnit ?? Double.random(in: 0..<1))
        intervalSeconds = seconds
        remainingSeconds = seconds
    }

    /// Applies new settings; reschedules when the range or enabled state changed.
    public mutating func apply(settings newSettings: WarmUpSettings, randomUnit: Double? = nil) {
        let clamped = newSettings.clamped()
        let rangeChanged = clamped.minMinutes != settings.minMinutes || clamped.maxMinutes != settings.maxMinutes
        let wasEnabled = settings.isEnabled
        settings = clamped
        if !clamped.isEnabled {
            isDue = false
            isPaused = false
            intervalSeconds = clamped.minMinutes * 60
            remainingSeconds = intervalSeconds
        } else if rangeChanged || !wasEnabled {
            let seconds = Self.randomIntervalSeconds(for: clamped, unit: randomUnit ?? Double.random(in: 0..<1))
            isDue = false
            intervalSeconds = seconds
            remainingSeconds = seconds
        }
    }
}
