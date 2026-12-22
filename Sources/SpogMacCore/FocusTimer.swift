import Foundation

public enum FocusPhase: String, Equatable {
    case work
    case shortBreak
    case longBreak

    public func displayTitle(for language: AppLanguage) -> String {
        let strings = PlannerStrings(language: language)
        switch self {
        case .work: return strings.focusPhaseWork
        case .shortBreak: return strings.focusPhaseShortBreak
        case .longBreak: return strings.focusPhaseLongBreak
        }
    }
}

/// A small, deterministic focus timer state machine driven by one-second ticks.
/// It performs no networking and has no background scheduling of its own.
public struct FocusSession: Equatable {
    public let settings: FocusSettings
    public private(set) var phase: FocusPhase
    public private(set) var isRunning: Bool
    public private(set) var remainingSeconds: Int
    public private(set) var completedWorkCycles: Int

    public init(settings: FocusSettings = FocusSettings()) {
        let clamped = settings.clamped()
        self.settings = clamped
        self.phase = .work
        self.isRunning = false
        self.remainingSeconds = clamped.workMinutes * 60
        self.completedWorkCycles = 0
    }

    public var totalSeconds: Int {
        switch phase {
        case .work: return settings.workMinutes * 60
        case .shortBreak: return settings.breakMinutes * 60
        case .longBreak: return settings.longBreakMinutes * 60
        }
    }

    public var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        let elapsed = totalSeconds - remainingSeconds
        return min(max(Double(elapsed) / Double(totalSeconds), 0), 1)
    }

    public var cycleNumber: Int {
        (completedWorkCycles % settings.cyclesBeforeLongBreak) + 1
    }

    public mutating func start() {
        isRunning = true
    }

    public mutating func pause() {
        isRunning = false
    }

    public mutating func reset() {
        isRunning = false
        phase = .work
        remainingSeconds = settings.workMinutes * 60
        completedWorkCycles = 0
    }

    /// Skips the current phase without counting a skipped work interval as completed.
    public mutating func skip() {
        let nextPhase: FocusPhase
        switch phase {
        case .work:
            let cycleJustFinished = completedWorkCycles % settings.cyclesBeforeLongBreak
            nextPhase = cycleJustFinished == settings.cyclesBeforeLongBreak - 1 ? .longBreak : .shortBreak
        case .shortBreak, .longBreak:
            nextPhase = .work
        }
        phase = nextPhase
        remainingSeconds = totalSecondsFor(nextPhase)
    }

    /// Advances by one second when running. Returns true when a phase finished.
    @discardableResult
    public mutating func tick() -> Bool {
        guard isRunning else { return false }
        if remainingSeconds > 1 {
            remainingSeconds -= 1
            return false
        }
        if phase == .work {
            completedWorkCycles += 1
        }
        let nextPhase: FocusPhase
        switch phase {
        case .work:
            nextPhase = completedWorkCycles % settings.cyclesBeforeLongBreak == 0 ? .longBreak : .shortBreak
        case .shortBreak, .longBreak:
            nextPhase = .work
        }
        phase = nextPhase
        remainingSeconds = totalSecondsFor(nextPhase)
        return true
    }

    private func totalSecondsFor(_ phase: FocusPhase) -> Int {
        switch phase {
        case .work: return settings.workMinutes * 60
        case .shortBreak: return settings.breakMinutes * 60
        case .longBreak: return settings.longBreakMinutes * 60
        }
    }
}
