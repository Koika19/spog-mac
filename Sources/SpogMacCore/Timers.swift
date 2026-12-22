import Foundation

/// A simple countdown timer state machine driven by one-second ticks.
/// It performs no networking and has no background scheduling of its own.
public struct CountdownTimer: Equatable {
    public private(set) var totalSeconds: Int
    public private(set) var remainingSeconds: Int
    public private(set) var isRunning: Bool
    public private(set) var hasFinished: Bool

    public init(totalSeconds: Int = 25 * 60) {
        let clamped = Self.clampSeconds(totalSeconds)
        self.totalSeconds = clamped
        self.remainingSeconds = clamped
        self.isRunning = false
        self.hasFinished = false
    }

    public var totalMinutes: Int {
        max(totalSeconds / 60, 1)
    }

    public var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        let elapsed = totalSeconds - remainingSeconds
        return min(max(Double(elapsed) / Double(totalSeconds), 0), 1)
    }

    /// Starts or resumes the countdown. A finished timer restarts from its full duration.
    public mutating func start() {
        if hasFinished {
            remainingSeconds = totalSeconds
            hasFinished = false
        }
        isRunning = true
    }

    public mutating func pause() {
        isRunning = false
    }

    public mutating func reset() {
        isRunning = false
        remainingSeconds = totalSeconds
        hasFinished = false
    }

    /// Changes the countdown duration in minutes and resets the timer.
    public mutating func setDuration(minutes: Int) {
        let seconds = Self.clampSeconds(minutes * 60)
        totalSeconds = seconds
        remainingSeconds = seconds
        isRunning = false
        hasFinished = false
    }

    /// Advances by one second when running. Returns true on the tick the timer reaches zero.
    @discardableResult
    public mutating func tick() -> Bool {
        guard isRunning, !hasFinished else { return false }
        if remainingSeconds > 1 {
            remainingSeconds -= 1
            return false
        }
        remainingSeconds = 0
        isRunning = false
        hasFinished = true
        return true
    }

    private static func clampSeconds(_ seconds: Int) -> Int {
        min(max(seconds, 1), 24 * 60 * 60)
    }
}

/// Settings for a neutral eye-rest reminder. Not medical advice and not a claim about vision.
public struct BreakReminderSettings: Codable, Equatable {
    public var isEnabled: Bool
    public var intervalMinutes: Int
    public var snoozeMinutes: Int
    public var quietHoursEnabled: Bool
    public var quietStartHour: Int
    public var quietEndHour: Int

    public init(
        isEnabled: Bool = false,
        intervalMinutes: Int = 20,
        snoozeMinutes: Int = 5,
        quietHoursEnabled: Bool = false,
        quietStartHour: Int = 22,
        quietEndHour: Int = 8
    ) {
        self.isEnabled = isEnabled
        self.intervalMinutes = intervalMinutes
        self.snoozeMinutes = snoozeMinutes
        self.quietHoursEnabled = quietHoursEnabled
        self.quietStartHour = quietStartHour
        self.quietEndHour = quietEndHour
    }

    public func clamped() -> BreakReminderSettings {
        BreakReminderSettings(
            isEnabled: isEnabled,
            intervalMinutes: min(max(intervalMinutes, 1), 180),
            snoozeMinutes: min(max(snoozeMinutes, 1), 60),
            quietHoursEnabled: quietHoursEnabled,
            quietStartHour: min(max(quietStartHour, 0), 23),
            quietEndHour: min(max(quietEndHour, 0), 23)
        )
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, intervalMinutes, snoozeMinutes, quietHoursEnabled, quietStartHour, quietEndHour
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            isEnabled: try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false,
            intervalMinutes: try container.decodeIfPresent(Int.self, forKey: .intervalMinutes) ?? 20,
            snoozeMinutes: try container.decodeIfPresent(Int.self, forKey: .snoozeMinutes) ?? 5,
            quietHoursEnabled: try container.decodeIfPresent(Bool.self, forKey: .quietHoursEnabled) ?? false,
            quietStartHour: try container.decodeIfPresent(Int.self, forKey: .quietStartHour) ?? 22,
            quietEndHour: try container.decodeIfPresent(Int.self, forKey: .quietEndHour) ?? 8
        )
    }
}

/// Counts down active time between eye-rest reminders. Driven by app ticks while enabled.
public struct BreakReminder: Equatable {
    public var settings: BreakReminderSettings
    public private(set) var remainingSeconds: Int
    public private(set) var isDue: Bool
    public private(set) var isPaused: Bool

    public init(settings: BreakReminderSettings = BreakReminderSettings()) {
        let clamped = settings.clamped()
        self.settings = clamped
        self.remainingSeconds = clamped.intervalMinutes * 60
        self.isDue = false
        self.isPaused = false
    }

    public var totalSeconds: Int {
        max(settings.intervalMinutes * 60, 1)
    }

    public var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        let elapsed = totalSeconds - remainingSeconds
        return min(max(Double(elapsed) / Double(totalSeconds), 0), 1)
    }

    /// True when `date` falls inside the configured quiet hours. Handles ranges across midnight.
    public func isInQuietHours(at date: Date, calendar: Calendar = .current) -> Bool {
        guard settings.quietHoursEnabled else { return false }
        let start = settings.quietStartHour
        let end = settings.quietEndHour
        guard start != end else { return false }
        let hour = calendar.component(.hour, from: date)
        if start < end {
            return hour >= start && hour < end
        }
        return hour >= start || hour < end
    }

    /// Advances by one second when enabled, not paused, not due, and not in quiet hours.
    /// Returns true on the tick the reminder becomes due.
    @discardableResult
    public mutating func tick(at date: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard settings.isEnabled, !isPaused, !isDue else { return false }
        guard !isInQuietHours(at: date, calendar: calendar) else { return false }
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

    /// Postpones the reminder by the configured snooze interval.
    public mutating func snooze() {
        isDue = false
        remainingSeconds = settings.snoozeMinutes * 60
    }

    /// Acknowledges the reminder and starts a fresh interval.
    public mutating func dismiss() {
        isDue = false
        remainingSeconds = settings.intervalMinutes * 60
    }

    /// Resets the countdown to a fresh interval and clears pause/due state.
    public mutating func reset() {
        remainingSeconds = settings.intervalMinutes * 60
        isDue = false
        isPaused = false
    }

    /// Applies new settings; resets the countdown when the interval changed.
    public mutating func apply(settings newSettings: BreakReminderSettings) {
        let clamped = newSettings.clamped()
        let intervalChanged = clamped.intervalMinutes != settings.intervalMinutes
        settings = clamped
        if !clamped.isEnabled {
            isDue = false
            isPaused = false
            remainingSeconds = clamped.intervalMinutes * 60
        } else if intervalChanged {
            isDue = false
            remainingSeconds = clamped.intervalMinutes * 60
        }
    }
}
