import XCTest

@testable import SpogMacCore

final class WarmUpTests: XCTestCase {
    func testRandomIntervalStaysInsideConfiguredRange() {
        let settings = WarmUpSettings(isEnabled: true, minMinutes: 35, maxMinutes: 70, snoozeMinutes: 10)
        XCTAssertEqual(WarmUpReminder.randomIntervalSeconds(for: settings, unit: 0), 35 * 60)
        XCTAssertEqual(WarmUpReminder.randomIntervalSeconds(for: settings, unit: 1), 70 * 60)
        let middle = WarmUpReminder.randomIntervalSeconds(for: settings, unit: 0.5)
        XCTAssertGreaterThanOrEqual(middle, 35 * 60)
        XCTAssertLessThanOrEqual(middle, 70 * 60)
        XCTAssertEqual(WarmUpReminder.randomIntervalSeconds(for: settings, unit: -5), 35 * 60)
        XCTAssertEqual(WarmUpReminder.randomIntervalSeconds(for: settings, unit: 5), 70 * 60)
        let fixed = WarmUpSettings(minMinutes: 20, maxMinutes: 20)
        XCTAssertEqual(WarmUpReminder.randomIntervalSeconds(for: fixed, unit: 0.9), 20 * 60)
    }

    func testSettingsClamping() {
        let clamped = WarmUpSettings(isEnabled: true, minMinutes: 1, maxMinutes: 900, snoozeMinutes: 0).clamped()
        XCTAssertEqual(clamped.minMinutes, 5)
        XCTAssertEqual(clamped.maxMinutes, 240)
        XCTAssertEqual(clamped.snoozeMinutes, 1)
        let inverted = WarmUpSettings(minMinutes: 80, maxMinutes: 30).clamped()
        XCTAssertEqual(inverted.minMinutes, 80)
        XCTAssertEqual(inverted.maxMinutes, 80)
    }

    func testTickDueSnoozeDismissResetsToNewRandomInterval() {
        let settings = WarmUpSettings(isEnabled: true, minMinutes: 10, maxMinutes: 20, snoozeMinutes: 3)
        var reminder = WarmUpReminder(settings: settings, randomUnit: 0)
        XCTAssertEqual(reminder.remainingSeconds, 600)
        XCTAssertEqual(reminder.intervalSeconds, 600)

        // Quiet hours block ticking without losing time.
        XCTAssertFalse(reminder.tick(isQuiet: true))
        XCTAssertEqual(reminder.remainingSeconds, 600)

        for _ in 0..<599 { XCTAssertFalse(reminder.tick()) }
        XCTAssertEqual(reminder.remainingSeconds, 1)
        XCTAssertTrue(reminder.tick())
        XCTAssertTrue(reminder.isDue)
        XCTAssertEqual(reminder.remainingSeconds, 0)
        XCTAssertEqual(reminder.progress, 1, accuracy: 0.0001)
        XCTAssertFalse(reminder.tick())

        reminder.snooze()
        XCTAssertFalse(reminder.isDue)
        XCTAssertEqual(reminder.remainingSeconds, 180)
        XCTAssertEqual(reminder.intervalSeconds, 180)
        for _ in 0..<180 { _ = reminder.tick() }
        XCTAssertTrue(reminder.isDue)

        reminder.dismiss(randomUnit: 1)
        XCTAssertFalse(reminder.isDue)
        XCTAssertEqual(reminder.intervalSeconds, 1200)
        XCTAssertEqual(reminder.remainingSeconds, 1200)

        reminder.reset(randomUnit: 0.5)
        XCTAssertEqual(reminder.intervalSeconds, 15 * 60)
        XCTAssertFalse(reminder.isPaused)
    }

    func testPauseResumeAndDisabledDoNotTick() {
        var reminder = WarmUpReminder(settings: WarmUpSettings(isEnabled: true, minMinutes: 10, maxMinutes: 10), randomUnit: 0)
        reminder.pause()
        XCTAssertFalse(reminder.tick())
        XCTAssertEqual(reminder.remainingSeconds, 600)
        reminder.resume()
        XCTAssertFalse(reminder.tick())
        XCTAssertEqual(reminder.remainingSeconds, 599)

        var disabled = WarmUpReminder(settings: WarmUpSettings(isEnabled: false, minMinutes: 10, maxMinutes: 10), randomUnit: 0)
        XCTAssertFalse(disabled.tick())
        XCTAssertEqual(disabled.remainingSeconds, 600)
    }

    func testApplySettingsReschedulesOnlyWhenRangeOrEnabledChanges() {
        let base = WarmUpSettings(isEnabled: true, minMinutes: 10, maxMinutes: 20, snoozeMinutes: 5)
        var reminder = WarmUpReminder(settings: base, randomUnit: 0)
        _ = reminder.tick()
        XCTAssertEqual(reminder.remainingSeconds, 599)

        // Same range, different snooze: countdown continues.
        reminder.apply(settings: WarmUpSettings(isEnabled: true, minMinutes: 10, maxMinutes: 20, snoozeMinutes: 8), randomUnit: 1)
        XCTAssertEqual(reminder.remainingSeconds, 599)
        XCTAssertEqual(reminder.settings.snoozeMinutes, 8)

        // Range changed: fresh random interval.
        reminder.apply(settings: WarmUpSettings(isEnabled: true, minMinutes: 30, maxMinutes: 40), randomUnit: 1)
        XCTAssertEqual(reminder.remainingSeconds, 2400)

        // Disabled stops and resets.
        reminder.apply(settings: WarmUpSettings(isEnabled: false, minMinutes: 30, maxMinutes: 40))
        XCTAssertFalse(reminder.isDue)
        XCTAssertEqual(reminder.remainingSeconds, 30 * 60)

        // Re-enabling schedules a new random interval.
        reminder.apply(settings: WarmUpSettings(isEnabled: true, minMinutes: 30, maxMinutes: 40), randomUnit: 0)
        XCTAssertEqual(reminder.remainingSeconds, 30 * 60)
    }

    func testOldSettingsWithoutWarmUpDecodeDefaults() throws {
        var settings = AppSettings()
        settings.warmUp = WarmUpSettings(isEnabled: false, minMinutes: 45, maxMinutes: 90, snoozeMinutes: 15)
        let data = try JSONEncoder().encode(settings)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "warmUp")
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertEqual(decoded.warmUp, WarmUpSettings())
        XCTAssertTrue(decoded.warmUp.isEnabled)
        XCTAssertEqual(decoded.warmUp.minMinutes, 35)
        XCTAssertEqual(decoded.warmUp.maxMinutes, 70)

        let roundTrip = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(roundTrip.warmUp, settings.warmUp)
    }

    func testEyeExerciseRoutineAndWarmUpMoves() {
        XCTAssertGreaterThanOrEqual(EyeExercise.all.count, 5)
        XCTAssertGreaterThanOrEqual(EyeExercise.warmUpMoves.count, 3)
        for exercise in EyeExercise.all + EyeExercise.warmUpMoves {
            XCTAssertFalse(exercise.title(for: .ru).isEmpty)
            XCTAssertFalse(exercise.title(for: .en).isEmpty)
            XCTAssertFalse(exercise.detail(for: .ru).isEmpty)
            XCTAssertFalse(exercise.detail(for: .en).isEmpty)
            XCTAssertFalse(exercise.icon.isEmpty)
            XCTAssertGreaterThanOrEqual(exercise.seconds, 5)
        }
        XCTAssertEqual(Set(EyeExercise.all.map(\.id)).count, EyeExercise.all.count)
        XCTAssertEqual(Set(EyeExercise.warmUpMoves.map(\.id)).count, EyeExercise.warmUpMoves.count)
    }
}
