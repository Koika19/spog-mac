import XCTest
@testable import SpogMacCore

final class ModulesTests: XCTestCase {
    // MARK: - Settings

    func testSettingsDefaultsEnableAllModulesAndClampValues() {
        let defaults = AppSettings()
        XCTAssertEqual(defaults.enabledModules, AppModule.allCases)
        XCTAssertTrue(defaults.isEnabled(.planner))
        XCTAssertTrue(defaults.isEnabled(.materials))

        let clamped = FocusSettings(workMinutes: 0, breakMinutes: 999, longBreakMinutes: -5, cyclesBeforeLongBreak: 1).clamped()
        XCTAssertEqual(clamped.workMinutes, 1)
        XCTAssertEqual(clamped.breakMinutes, 60)
        XCTAssertEqual(clamped.longBreakMinutes, 1)
        XCTAssertEqual(clamped.cyclesBeforeLongBreak, 2)
    }

    func testSettingsToggleModuleAndRoundTrip() throws {
        var settings = AppSettings()
        settings.setModule(.notes, enabled: false)
        XCTAssertFalse(settings.isEnabled(.notes))
        XCTAssertTrue(settings.isEnabled(.planner))

        settings.setModule(.notes, enabled: true)
        XCTAssertEqual(settings.enabledModules, AppModule.allCases)

        var focus = settings.focus
        focus.workMinutes = 40
        settings.focus = focus
        settings.appearance = .dark
        settings.accentPalette = .orange
        XCTAssertEqual(AppearanceMode.dark.displayTitle(for: .ru), "Тёмная")
        XCTAssertEqual(AccentPalette.orange.displayTitle(for: .en), "Orange")

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("spog-settings-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try AppSettingsStore.save(settings, to: url)
        XCTAssertEqual(AppSettingsStore.load(from: url), settings)
        XCTAssertEqual(AppSettingsStore.load(from: url.appendingPathExtension("missing")), AppSettings())
    }

    // MARK: - Focus timer

    func testFocusSessionTransitionsToBreaksAndCountsCycles() {
        var session = FocusSession(settings: FocusSettings(workMinutes: 1, breakMinutes: 1, longBreakMinutes: 2, cyclesBeforeLongBreak: 2))
        XCTAssertEqual(session.phase, .work)
        XCTAssertEqual(session.remainingSeconds, 60)
        XCTAssertFalse(session.isRunning)

        // Ticks while paused do nothing.
        XCTAssertFalse(session.tick())
        XCTAssertEqual(session.remainingSeconds, 60)

        session.start()
        for _ in 0..<59 { XCTAssertFalse(session.tick()) }
        XCTAssertEqual(session.remainingSeconds, 1)
        XCTAssertTrue(session.tick())
        XCTAssertEqual(session.phase, .shortBreak)
        XCTAssertEqual(session.completedWorkCycles, 1)
        XCTAssertEqual(session.remainingSeconds, 60)

        for _ in 0..<60 { _ = session.tick() }
        XCTAssertEqual(session.phase, .work)

        for _ in 0..<60 { _ = session.tick() }
        XCTAssertEqual(session.phase, .longBreak)
        XCTAssertEqual(session.completedWorkCycles, 2)
        XCTAssertEqual(session.remainingSeconds, 120)
        XCTAssertEqual(session.cycleNumber, 1)
    }

    func testFocusSessionPauseSkipAndReset() {
        var session = FocusSession(settings: FocusSettings(workMinutes: 2, breakMinutes: 1, longBreakMinutes: 3, cyclesBeforeLongBreak: 2))
        session.start()
        _ = session.tick()
        XCTAssertEqual(session.remainingSeconds, 119)
        session.pause()
        _ = session.tick()
        XCTAssertEqual(session.remainingSeconds, 119)

        session.skip()
        XCTAssertEqual(session.phase, .shortBreak)
        XCTAssertEqual(session.completedWorkCycles, 0)
        XCTAssertFalse(session.isRunning)

        session.skip()
        XCTAssertEqual(session.phase, .work)
        XCTAssertEqual(session.remainingSeconds, 120)

        session.start()
        _ = session.tick()
        session.reset()
        XCTAssertEqual(session.phase, .work)
        XCTAssertEqual(session.remainingSeconds, 120)
        XCTAssertEqual(session.completedWorkCycles, 0)
        XCTAssertFalse(session.isRunning)
    }

    // MARK: - Notes

    func testNotesCreateUpdateFilterAndRemove() throws {
        var notes = NotesCollection()
        let first = try notes.addValidated(title: "Лекция 1", body: "Пределы и производные", date: Date(timeIntervalSince1970: 100))
        let second = try notes.addValidated(title: "", body: "Купить тетрадь\nИ ручку", date: Date(timeIntervalSince1970: 200))
        XCTAssertEqual(notes.notes.map(\.id), [second.id, first.id])
        XCTAssertEqual(second.effectiveTitle, "Купить тетрадь")
        XCTAssertEqual(notes.filtered(query: "производ").map(\.id), [first.id])
        XCTAssertEqual(notes.filtered(query: "ТЕТРАДЬ").map(\.id), [second.id])
        XCTAssertEqual(notes.filtered(query: "  ").count, 2)

        XCTAssertThrowsError(try notes.addValidated(title: " ", body: "\n")) { error in
            XCTAssertEqual(error as? NoteError, .empty)
        }

        var updated = second
        updated.title = "Список дел"
        updated.updatedAt = Date(timeIntervalSince1970: 300)
        try notes.updateValidated(updated)
        XCTAssertEqual(notes.notes.first?.title, "Список дел")

        var blank = updated
        blank.title = "  "
        blank.body = "\n"
        XCTAssertThrowsError(try notes.updateValidated(blank)) { error in
            XCTAssertEqual(error as? NoteError, .empty)
        }

        let missing = Note(id: UUID(), title: "Нет", body: "Нет")
        XCTAssertThrowsError(try notes.updateValidated(missing)) { error in
            XCTAssertEqual(error as? NoteError, .notFound)
        }

        XCTAssertTrue(notes.remove(id: first.id))
        XCTAssertFalse(notes.remove(id: first.id))
        XCTAssertEqual(notes.notes.count, 1)
    }

    func testNotesStoreRoundTrip() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("spog-notes-\(UUID().uuidString)/notes.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var notes = NotesCollection()
        _ = try notes.addValidated(title: "Идея", body: "Сделать планер", date: Date(timeIntervalSince1970: 1_800_000_000))
        try NotesStore.save(notes, to: url)
        let loaded = NotesStore.load(from: url)
        XCTAssertEqual(loaded.notes.count, 1)
        XCTAssertEqual(loaded.notes.first?.title, "Идея")
        XCTAssertEqual(loaded.notes.first?.updatedAt, Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertTrue(NotesStore.load(from: url.appendingPathExtension("missing")).notes.isEmpty)
    }

    // MARK: - Materials

    func testMaterialsAddRenameCategorizeAndRemove() throws {
        var library = MaterialsLibrary()
        let submission = try library.addFolder(name: "Лабораторные по физике", path: "/tmp/labs/../labs/physics", category: .submission)
        XCTAssertEqual(submission.path, "/tmp/labs/physics")
        let theory = try library.addFolder(name: "Теория к экзамену", path: "/tmp/theory", category: .theory)
        XCTAssertEqual(library.folders.count, 2)
        XCTAssertEqual(library.folders(in: .theory).map(\.id), [theory.id])

        XCTAssertThrowsError(try library.addFolder(name: "Дубль", path: "/tmp/labs/physics")) { error in
            XCTAssertEqual(error as? MaterialError, .duplicate)
        }
        XCTAssertThrowsError(try library.addFolder(name: " ", path: "/tmp/x")) { error in
            XCTAssertEqual(error as? MaterialError, .emptyName)
        }
        XCTAssertThrowsError(try library.addFolder(name: "X", path: "  ")) { error in
            XCTAssertEqual(error as? MaterialError, .emptyPath)
        }

        try library.rename(id: submission.id, name: "Физика: лабы")
        XCTAssertEqual(library.folder(id: submission.id)?.name, "Физика: лабы")
        try library.setCategory(id: submission.id, category: .other)
        XCTAssertEqual(library.folder(id: submission.id)?.category, .other)

        XCTAssertThrowsError(try library.rename(id: submission.id, name: " ")) { error in
            XCTAssertEqual(error as? MaterialError, .emptyName)
        }
        XCTAssertThrowsError(try library.rename(id: UUID(), name: "X")) { error in
            XCTAssertEqual(error as? MaterialError, .notFound)
        }
        XCTAssertThrowsError(try library.setCategory(id: UUID(), category: .theory)) { error in
            XCTAssertEqual(error as? MaterialError, .notFound)
        }

        XCTAssertTrue(library.remove(id: submission.id))
        XCTAssertFalse(library.remove(id: submission.id))
        XCTAssertNil(library.folder(id: submission.id))
    }

    func testMaterialsStoreRoundTripAndCategoryFallback() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("spog-materials-\(UUID().uuidString)/materials.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var library = MaterialsLibrary()
        _ = try library.addFolder(name: "Теория", path: "/tmp/theory", category: .theory, bookmark: Data([1, 2, 3]), date: Date(timeIntervalSince1970: 1_800_000_000))
        try MaterialsStore.save(library, to: url)
        let loaded = MaterialsStore.load(from: url)
        XCTAssertEqual(loaded, library)
        XCTAssertEqual(loaded.folders.first?.bookmark, Data([1, 2, 3]))
        XCTAssertTrue(MaterialsStore.load(from: url.appendingPathExtension("missing")).folders.isEmpty)

        // Older files without a category decode as submission materials.
        let legacy = """
        {"folders":[{"id":"\(UUID().uuidString)","name":"Old","path":"/tmp/old","addedAt":"2026-01-01T00:00:00Z"}]}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(MaterialsLibrary.self, from: Data(legacy.utf8))
        XCTAssertEqual(decoded.folders.first?.category, .submission)
    }

    // MARK: - Schedule and daily plan

    func testWeekdayMappingAndToday() throws {
        XCTAssertEqual(Weekday(calendarWeekday: 1), .sunday)
        XCTAssertEqual(Weekday(calendarWeekday: 2), .monday)
        XCTAssertEqual(Weekday(calendarWeekday: 7), .saturday)
        XCTAssertEqual(Weekday.mondayFirstOrder.first, .monday)
        XCTAssertEqual(Weekday.mondayFirstOrder.last, .sunday)
        XCTAssertEqual(Weekday.monday.displayTitle(for: .ru), "Понедельник")
        XCTAssertEqual(Weekday.sunday.displayTitle(for: .en), "Sunday")

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22))! // Tuesday
        XCTAssertEqual(Weekday.today(calendar: calendar, date: date), .tuesday)
    }

    func testScheduleCRUDValidationAndQueries() throws {
        var schedule = ClassSchedule()
        let monday = ClassMeeting(course: " Матанализ ", room: "301", weekday: .monday, startMinutes: 9 * 60, endMinutes: 10 * 60 + 30)
        let tuesday = ClassMeeting(course: "Физика", room: "205", weekday: .tuesday, startMinutes: 11 * 60, endMinutes: 12 * 60 + 30)
        try schedule.addValidated(monday)
        try schedule.addValidated(tuesday)
        XCTAssertEqual(schedule.meetings.count, 2)
        XCTAssertEqual(schedule.meetings.first?.course, "Матанализ")
        XCTAssertEqual(schedule.meetings(for: .monday).count, 1)
        XCTAssertEqual(schedule.meetings(for: .sunday).count, 0)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let tuesdayDate = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22))!
        XCTAssertEqual(schedule.meetings(on: tuesdayDate, calendar: calendar).map(\.course), ["Физика"])

        XCTAssertThrowsError(try schedule.addValidated(ClassMeeting(course: " ", weekday: .monday, startMinutes: 540, endMinutes: 600))) { error in
            XCTAssertEqual(error as? ScheduleError, .emptyCourse)
        }
        XCTAssertThrowsError(try schedule.addValidated(ClassMeeting(course: "Химия", weekday: .monday, startMinutes: 600, endMinutes: 600))) { error in
            XCTAssertEqual(error as? ScheduleError, .invalidTime)
        }
        XCTAssertThrowsError(try schedule.addValidated(ClassMeeting(course: "Матанализ", weekday: .monday, startMinutes: 540, endMinutes: 630))) { error in
            XCTAssertEqual(error as? ScheduleError, .duplicate)
        }

        let updated = ClassMeeting(
            id: schedule.meetings[0].id,
            course: "Физика",
            room: "205",
            weekday: .tuesday,
            startMinutes: 11 * 60,
            endMinutes: 12 * 60 + 30
        )
        XCTAssertThrowsError(try schedule.updateValidated(updated)) { error in
            XCTAssertEqual(error as? ScheduleError, .duplicate)
        }

        var edited = schedule.meetings[0]
        edited.room = "302"
        edited.startMinutes = 8 * 60
        edited.endMinutes = 9 * 60 + 30
        try schedule.updateValidated(edited)
        XCTAssertEqual(schedule.meetings(for: .monday).first?.room, "302")
        XCTAssertEqual(schedule.meetings(for: .monday).first?.startMinutes, 8 * 60)

        let missing = ClassMeeting(course: "Нет", weekday: .friday, startMinutes: 540, endMinutes: 600)
        XCTAssertThrowsError(try schedule.updateValidated(missing)) { error in
            XCTAssertEqual(error as? ScheduleError, .notFound)
        }

        XCTAssertTrue(schedule.remove(id: tuesday.id))
        XCTAssertFalse(schedule.remove(id: tuesday.id))
        XCTAssertEqual(schedule.meetings.count, 1)
    }

    func testScheduleStoreRoundTripAndPlannerDayQueries() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("spog-schedule-\(UUID().uuidString)/schedule.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var schedule = ClassSchedule()
        try schedule.addValidated(ClassMeeting(course: "Информатика", room: "А-101", weekday: .wednesday, startMinutes: 13 * 60 + 30, endMinutes: 15 * 60, note: "Практика"))
        try ScheduleStore.save(schedule, to: url)
        XCTAssertEqual(ScheduleStore.load(from: url), schedule)
        XCTAssertTrue(ScheduleStore.load(from: url.appendingPathExtension("missing")).meetings.isEmpty)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 12))!
        let todayTask = StudyTask(course: "Физика", title: "Лаба", kind: .test, dueDate: calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 18))!)
        let tomorrowTask = StudyTask(course: "Физика", title: "Зачёт", kind: .test, dueDate: calendar.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 10))!)
        let overdueTask = StudyTask(course: "Физика", title: "Отчёт", kind: .coursework, dueDate: calendar.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 10))!)
        let doneTask = StudyTask(course: "Физика", title: "Готово", kind: .test, dueDate: todayTask.dueDate, status: .done)
        var planner = SemesterPlanner(semesterName: "Семестр")
        for task in [todayTask, tomorrowTask, overdueTask, doneTask] {
            try planner.addTaskValidated(task)
        }
        XCTAssertEqual(planner.tasks(on: day, calendar: calendar).map(\.title), ["Лаба"])
        XCTAssertEqual(planner.overdueTasks(from: day, calendar: calendar).map(\.title), ["Отчёт"])
    }

    // MARK: - Backup between Mac and iOS

    func testBackupRoundTripPreservesPlannerAndSchedule() throws {
        var planner = SemesterPlanner(semesterName: "Осень 2026")
        try planner.addTaskValidated(StudyTask(
            course: "Матанализ",
            title: "Экзамен",
            kind: .exam,
            dueDate: Date(timeIntervalSince1970: 1_800_000_000),
            status: .inProgress
        ))
        try planner.addTaskValidated(StudyTask(
            course: "Физика",
            title: "Лаба №3",
            kind: .test,
            dueDate: Date(timeIntervalSince1970: 1_800_100_000)
        ))
        var schedule = ClassSchedule()
        try schedule.addValidated(ClassMeeting(
            course: "Матанализ",
            room: "301",
            weekday: .tuesday,
            startMinutes: 9 * 60,
            endMinutes: 10 * 60 + 30,
            note: "Семинар"
        ))

        let backup = SpogBackup(
            exportedAt: Date(timeIntervalSince1970: 1_799_000_000),
            planner: planner,
            schedule: schedule
        )
        let data = try SpogBackupStore.data(for: backup)
        XCTAssertTrue(String(data: data, encoding: .utf8)?.contains("\"version\"") ?? false)
        let restored = try SpogBackupStore.backup(from: data)
        XCTAssertEqual(restored, backup)
        XCTAssertEqual(restored.planner.tasks.count, 2)
        XCTAssertEqual(restored.planner.tasks.first?.status, .inProgress)
        XCTAssertEqual(restored.schedule.meetings.first?.room, "301")

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("spog-backup-\(UUID().uuidString)/backup.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try SpogBackupStore.write(backup, to: url)
        XCTAssertEqual(try SpogBackupStore.read(from: url), backup)
    }

    func testBackupRejectsUnsupportedVersionAndInvalidData() throws {
        let future = SpogBackup(
            version: SpogBackup.currentVersion + 1,
            planner: SemesterPlanner(semesterName: "Семестр")
        )
        let futureData = try SpogBackupStore.data(for: future)
        XCTAssertThrowsError(try SpogBackupStore.backup(from: futureData)) { error in
            XCTAssertEqual(error as? SpogBackupError, .unsupportedVersion(future.version))
        }
        XCTAssertThrowsError(try SpogBackupStore.backup(from: Data("not json".utf8)))
        XCTAssertEqual(SpogBackupStore.suggestedFileName(date: Date(timeIntervalSince1970: 0)).hasPrefix("spog-planner-"), true)
    }

    // MARK: - Commands and shortcuts

    func testShortcutDisplayAndDefaults() {
        let binding = ShortcutBinding(key: "N", modifiers: [.command, .shift])
        XCTAssertEqual(binding.key, "n")
        XCTAssertEqual(binding.display, "⇧⌘N")
        XCTAssertTrue(binding.isUsable)
        XCTAssertFalse(ShortcutBinding(key: "n", modifiers: []).isUsable)
        XCTAssertEqual(ShortcutBinding(key: "n", modifiers: []).display, "")

        let settings = ShortcutSettings()
        XCTAssertEqual(settings.binding(for: .openHome)?.display, "⌘1")
        XCTAssertEqual(settings.binding(for: .openSettings)?.display, "⌘,")
        XCTAssertEqual(settings.binding(for: .newNote)?.display, "⇧⌘N")
        XCTAssertEqual(settings.binding(for: .toggleFocus)?.display, "⇧⌘F")
        for command in AppCommand.allCases {
            XCTAssertNotNil(settings.binding(for: command), "Missing default shortcut for \(command)")
        }
    }

    func testShortcutConflictDetectionAndEditing() {
        var shortcuts = ShortcutSettings()
        let candidate = ShortcutBinding(key: "1", modifiers: [.command])
        XCTAssertEqual(shortcuts.command(using: candidate, excluding: .openPlanner), .openHome)
        XCTAssertNil(shortcuts.command(using: candidate, excluding: .openHome))

        shortcuts.set(nil, for: .newTask)
        XCTAssertNil(shortcuts.binding(for: .newTask))

        let custom = ShortcutBinding(key: "t", modifiers: [.command, .option])
        shortcuts.set(custom, for: .newTask)
        XCTAssertEqual(shortcuts.binding(for: .newTask), custom)

        shortcuts.resetToDefaults()
        XCTAssertEqual(shortcuts.binding(for: .newTask)?.display, "⌘N")

        var defaultsMissing: [String: ShortcutBinding] = [:]
        defaultsMissing[AppCommand.openNotes.rawValue] = ShortcutBinding(key: "l", modifiers: [.command])
        let decoded = ShortcutSettings(bindings: defaultsMissing)
        // Only explicitly stored bindings survive decoding; absent commands have no shortcut.
        XCTAssertEqual(decoded.binding(for: .openNotes)?.display, "⌘L")
        XCTAssertNil(decoded.binding(for: .openHome))
    }

    func testAppSettingsPersistCustomShortcuts() throws {
        var settings = AppSettings()
        let custom = ShortcutBinding(key: "k", modifiers: [.command, .shift])
        settings.shortcuts.set(custom, for: .openSettings)
        settings.shortcuts.set(nil, for: .openMaterials)

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("spog-settings-shortcuts-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try AppSettingsStore.save(settings, to: url)
        let loaded = AppSettingsStore.load(from: url)
        XCTAssertEqual(loaded.shortcuts.binding(for: .openSettings), custom)
        XCTAssertNil(loaded.shortcuts.binding(for: .openMaterials))
        XCTAssertEqual(loaded.shortcuts.binding(for: .openHome)?.display, "⌘1")

        XCTAssertEqual(AppCommand.newNote.title(for: .ru), "Новая заметка")
        XCTAssertEqual(AppCommand.toggleFocus.details(for: .en), "Starts or pauses the current focus session.")
        XCTAssertEqual(PlannerStrings(language: .ru).guideTitle, "Справка")
        XCTAssertEqual(PlannerStrings(language: .en).settingsShortcutsReset, "Reset to defaults")
    }


    // MARK: - Countdown timer and eye-rest reminder

    func testCountdownTimerStartPauseResetAndFinish() {
        var timer = CountdownTimer(totalSeconds: 120)
        XCTAssertEqual(timer.remainingSeconds, 120)
        XCTAssertFalse(timer.isRunning)
        XCTAssertFalse(timer.tick())

        timer.start()
        XCTAssertTrue(timer.isRunning)
        XCTAssertFalse(timer.tick())
        XCTAssertEqual(timer.remainingSeconds, 119)
        XCTAssertEqual(timer.progress, 1.0 / 120.0, accuracy: 0.0001)

        timer.pause()
        XCTAssertFalse(timer.tick())
        XCTAssertEqual(timer.remainingSeconds, 119)

        timer.start()
        for _ in 0..<118 {
            XCTAssertFalse(timer.tick())
        }
        XCTAssertEqual(timer.remainingSeconds, 1)
        XCTAssertTrue(timer.tick())
        XCTAssertEqual(timer.remainingSeconds, 0)
        XCTAssertTrue(timer.hasFinished)
        XCTAssertFalse(timer.isRunning)
        XCTAssertFalse(timer.tick())

        timer.start()
        XCTAssertTrue(timer.isRunning)
        XCTAssertFalse(timer.hasFinished)
        XCTAssertEqual(timer.remainingSeconds, 120)

        timer.setDuration(minutes: 5)
        XCTAssertEqual(timer.totalSeconds, 300)
        XCTAssertEqual(timer.remainingSeconds, 300)
        XCTAssertFalse(timer.isRunning)
        XCTAssertFalse(timer.hasFinished)

        timer.setDuration(minutes: 0)
        XCTAssertEqual(timer.totalSeconds, 1)
        timer.setDuration(minutes: 9999)
        XCTAssertEqual(timer.totalSeconds, 24 * 60 * 60)
    }

    func testBreakReminderTicksSnoozesDismissesAndPauses() {
        var reminder = BreakReminder(settings: BreakReminderSettings(
            isEnabled: true,
            intervalMinutes: 1,
            snoozeMinutes: 2
        ))
        XCTAssertEqual(reminder.remainingSeconds, 60)
        for _ in 0..<59 {
            XCTAssertFalse(reminder.tick())
        }
        XCTAssertEqual(reminder.remainingSeconds, 1)
        XCTAssertTrue(reminder.tick())
        XCTAssertTrue(reminder.isDue)
        XCTAssertEqual(reminder.remainingSeconds, 0)
        XCTAssertFalse(reminder.tick())

        reminder.snooze()
        XCTAssertFalse(reminder.isDue)
        XCTAssertEqual(reminder.remainingSeconds, 120)

        reminder.dismiss()
        XCTAssertFalse(reminder.isDue)
        XCTAssertEqual(reminder.remainingSeconds, 60)

        reminder.pause()
        XCTAssertTrue(reminder.isPaused)
        XCTAssertFalse(reminder.tick())
        XCTAssertEqual(reminder.remainingSeconds, 60)

        reminder.resume()
        XCTAssertFalse(reminder.isPaused)
        XCTAssertFalse(reminder.tick())
        XCTAssertEqual(reminder.remainingSeconds, 59)

        reminder.reset()
        XCTAssertEqual(reminder.remainingSeconds, 60)
        XCTAssertFalse(reminder.isDue)
        XCTAssertFalse(reminder.isPaused)
    }

    func testBreakReminderQuietHoursIncludingOvernightRange() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        func date(hour: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: hour))!
        }

        let overnight = BreakReminderSettings(
            isEnabled: true,
            intervalMinutes: 20,
            snoozeMinutes: 5,
            quietHoursEnabled: true,
            quietStartHour: 22,
            quietEndHour: 8
        )
        var reminder = BreakReminder(settings: overnight)
        XCTAssertTrue(reminder.isInQuietHours(at: date(hour: 23), calendar: calendar))
        XCTAssertTrue(reminder.isInQuietHours(at: date(hour: 7), calendar: calendar))
        XCTAssertFalse(reminder.isInQuietHours(at: date(hour: 8), calendar: calendar))
        XCTAssertFalse(reminder.isInQuietHours(at: date(hour: 14), calendar: calendar))
        XCTAssertFalse(reminder.tick(at: date(hour: 23), calendar: calendar))
        XCTAssertEqual(reminder.remainingSeconds, 1200)
        XCTAssertFalse(reminder.tick(at: date(hour: 9), calendar: calendar))
        XCTAssertEqual(reminder.remainingSeconds, 1199)
        XCTAssertFalse(reminder.isDue)

        let noQuietWhenOff = BreakReminderSettings(
            isEnabled: true,
            intervalMinutes: 20,
            snoozeMinutes: 5,
            quietHoursEnabled: false,
            quietStartHour: 22,
            quietEndHour: 8
        )
        XCTAssertFalse(BreakReminder(settings: noQuietWhenOff).isInQuietHours(at: date(hour: 23), calendar: calendar))

        let sameHour = BreakReminderSettings(
            isEnabled: true,
            intervalMinutes: 20,
            snoozeMinutes: 5,
            quietHoursEnabled: true,
            quietStartHour: 9,
            quietEndHour: 9
        )
        XCTAssertFalse(BreakReminder(settings: sameHour).isInQuietHours(at: date(hour: 9), calendar: calendar))

        var disabled = BreakReminder(settings: BreakReminderSettings(isEnabled: false, intervalMinutes: 1))
        XCTAssertFalse(disabled.tick())
        XCTAssertEqual(disabled.remainingSeconds, 60)
    }

    func testBreakReminderApplySettingsAndClamping() {
        let clamped = BreakReminderSettings(
            isEnabled: true,
            intervalMinutes: 0,
            snoozeMinutes: 999,
            quietHoursEnabled: true,
            quietStartHour: -3,
            quietEndHour: 42
        ).clamped()
        XCTAssertEqual(clamped.intervalMinutes, 1)
        XCTAssertEqual(clamped.snoozeMinutes, 60)
        XCTAssertEqual(clamped.quietStartHour, 0)
        XCTAssertEqual(clamped.quietEndHour, 23)

        var reminder = BreakReminder(settings: BreakReminderSettings(isEnabled: true, intervalMinutes: 10, snoozeMinutes: 3))
        XCTAssertEqual(reminder.remainingSeconds, 600)

        reminder.apply(settings: BreakReminderSettings(isEnabled: true, intervalMinutes: 30, snoozeMinutes: 5))
        XCTAssertEqual(reminder.remainingSeconds, 1800)
        XCTAssertEqual(reminder.settings.snoozeMinutes, 5)

        reminder.apply(settings: BreakReminderSettings(isEnabled: true, intervalMinutes: 30, snoozeMinutes: 5))
        XCTAssertEqual(reminder.remainingSeconds, 1800)

        reminder.apply(settings: BreakReminderSettings(isEnabled: false, intervalMinutes: 30, snoozeMinutes: 5))
        XCTAssertFalse(reminder.isDue)
        XCTAssertFalse(reminder.isPaused)
    }

    func testAppSettingsDecodesWithoutBreakReminderKey() throws {
        var settings = AppSettings()
        settings.breakReminder = BreakReminderSettings(
            isEnabled: true,
            intervalMinutes: 30,
            snoozeMinutes: 10,
            quietHoursEnabled: true,
            quietStartHour: 23,
            quietEndHour: 7
        )

        let data = try JSONEncoder().encode(settings)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertNotNil(object["breakReminder"])
        object.removeValue(forKey: "breakReminder")
        let legacyData = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: legacyData)
        XCTAssertEqual(decoded.breakReminder, BreakReminderSettings())

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("spog-settings-break-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try AppSettingsStore.save(settings, to: url)
        XCTAssertEqual(AppSettingsStore.load(from: url).breakReminder, settings.breakReminder)

        let ru = PlannerStrings(language: .ru)
        let en = PlannerStrings(language: .en)
        XCTAssertEqual(ru.focusTabTimer, "Таймер")
        XCTAssertEqual(en.focusTabEyeRest, "Eye rest")
        XCTAssertEqual(ru.timerFinished, "Время вышло!")
        XCTAssertEqual(en.eyeRestSnoozeButton, "Snooze")
        XCTAssertEqual(ru.eyeRestDueTitle, "Пора немного отдохнуть глазами")
    }


    // MARK: - Clipboard history

    // MARK: - Work library

    func testWorkLibraryItemsAndComments() throws {
        let base = Date(timeIntervalSince1970: 1_800_000_000)
        var library = WorkLibrary()
        XCTAssertNil(library.addItem(name: "   "))
        let deadline = base.addingTimeInterval(86_400)
        let item = try XCTUnwrap(library.addItem(name: "  Client report  ", deadline: deadline))
        XCTAssertEqual(item.name, "Client report")
        XCTAssertEqual(library.items.count, 1)

        library.addComment(itemID: item.id, text: "  Send draft first  ")
        library.addComment(itemID: item.id, text: "   ")
        library.addComment(itemID: UUID(), text: "orphan")
        XCTAssertEqual(library.items[0].comments.map(\.text), ["Send draft first"])

        let commentID = library.items[0].comments[0].id
        library.removeComment(itemID: item.id, commentID: commentID)
        XCTAssertTrue(library.items[0].comments.isEmpty)

        XCTAssertEqual(library.items(matching: "client").count, 1)
        XCTAssertEqual(library.items(matching: "nope").count, 0)
        XCTAssertEqual(library.items(matching: "").count, 1)

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("spog-work-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try WorkStore.save(library, to: url)
        XCTAssertEqual(WorkStore.load(from: url), library)
        XCTAssertEqual(WorkStore.load(from: url.appendingPathExtension("missing")), WorkLibrary())

        library.removeItem(id: item.id)
        XCTAssertTrue(library.items.isEmpty)
    }

    // MARK: - Display presets

    func testDisplayPresetLibraryAddRenameRemoveAndStore() throws {
        let placements = [
            DisplayPlacement(displayID: 1, originX: 0, originY: 0, name: "Built-in"),
            DisplayPlacement(displayID: 2, originX: 0, originY: 1080, name: "External"),
        ]
        var library = DisplayPresetLibrary()
        XCTAssertThrowsError(try library.addPreset(name: "  ", placements: placements)) { error in
            XCTAssertEqual(error as? DisplayPresetError, .emptyName)
        }
        XCTAssertThrowsError(try library.addPreset(name: "Below", placements: [])) { error in
            XCTAssertEqual(error as? DisplayPresetError, .emptyPlacements)
        }
        let preset = try library.addPreset(name: "Laptop below", placements: placements)
        XCTAssertEqual(preset.name, "Laptop below")
        XCTAssertThrowsError(try library.addPreset(name: " laptop BELOW ", placements: placements)) { error in
            XCTAssertEqual(error as? DisplayPresetError, .duplicateName)
        }

        try library.rename(id: preset.id, name: "Laptop bottom")
        XCTAssertEqual(library.presets[0].name, "Laptop bottom")
        XCTAssertThrowsError(try library.rename(id: UUID(), name: "X")) { error in
            XCTAssertEqual(error as? DisplayPresetError, .notFound)
        }
        XCTAssertThrowsError(try library.updatePlacements(id: preset.id, placements: [])) { error in
            XCTAssertEqual(error as? DisplayPresetError, .emptyPlacements)
        }
        try library.updatePlacements(id: preset.id, placements: [placements[0]])
        XCTAssertEqual(library.presets[0].placements.count, 1)

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("spog-displays-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try DisplayPresetStore.save(library, to: url)
        XCTAssertEqual(DisplayPresetStore.load(from: url), library)
        XCTAssertEqual(DisplayPresetStore.load(from: url.appendingPathExtension("missing")), DisplayPresetLibrary())

        library.removePreset(id: preset.id)
        XCTAssertTrue(library.presets.isEmpty)
    }

    func testDisplayManagerReadsCurrentPlacements() {
        let placements = DisplayManager.currentPlacements()
        // In a headless CI there may be no active displays; on a Mac at least one is expected.
        for placement in placements {
            XCTAssertFalse(placement.name.isEmpty)
        }
    }

    // MARK: - Layout settings

    func testLayoutSettingsDefaultsClampingAndLegacyDecode() throws {
        XCTAssertEqual(LayoutSettings().sidebarPosition, .sidebarLeft)
        XCTAssertEqual(LayoutSettings().sidebarWidth, 232)
        XCTAssertEqual(LayoutSettings(sidebarPosition: .sidebarRight, sidebarWidth: 10).clamped().sidebarWidth, 180)
        XCTAssertEqual(LayoutSettings(sidebarPosition: .sidebarBottom, sidebarWidth: 999).clamped().sidebarWidth, 400)

        let legacy = Data("{}".utf8)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: legacy)
        XCTAssertEqual(decoded.layout, LayoutSettings())
        XCTAssertTrue(decoded.isEnabled(.work))
        XCTAssertTrue(decoded.isEnabled(.displays))

        let ru = PlannerStrings(language: .ru)
        let en = PlannerStrings(language: .en)
        XCTAssertEqual(ru.moduleDisplays, "Дисплеи")
        XCTAssertEqual(en.moduleWork, "Work")
        XCTAssertEqual(ru.displaysApply, "Применить")
        XCTAssertEqual(en.layoutSidebarLeft, "Sidebar left")
        XCTAssertEqual(ru.layoutSidebarBottom, "Панель снизу")
        XCTAssertEqual(en.settingsLayout, "Window layout")
    }

    func testLocalizationFormatsNumericCounters() {
        let en = PlannerStrings(language: .en)
        let ru = PlannerStrings(language: .ru)
        XCTAssertEqual(en.workItemsCount(3), "3 items")
        XCTAssertEqual(en.homeMaterialsSummary(2), "2 folders linked")
        XCTAssertEqual(en.homeSessionsDone(4), "Completed focus sessions: 4")
        XCTAssertEqual(en.focusCycle(2, of: 5), "Session 2 of 5")
        XCTAssertEqual(en.focusCompleted(4), "Completed focus sessions: 4")
        XCTAssertEqual(en.materialsItemsCount(7), "7 items")
        XCTAssertEqual(en.homeTimelineInMinutes(15), "In 15 min")
        XCTAssertEqual(en.dueInMinutes(15), "In 15 min")
        XCTAssertEqual(en.dueInDays(3), "In 3 d")
        XCTAssertEqual(en.dueOverdueDays(2), "2 d overdue")
        XCTAssertEqual(en.notesCharacters(12), "Characters: 12")
        XCTAssertEqual(ru.notesCharacters(12), "Символов: 12")
        XCTAssertEqual(en.homeOverdue(3), "Overdue: 3")
        XCTAssertEqual(en.settingsImported(tasks: 2, classes: 3), "Backup imported: 2 tasks, 3 classes.")
        XCTAssertEqual(en.displaysPlacements(2), "2 displays")
        XCTAssertEqual(en.homeClipboardSummary(3), "3 saved items")
        XCTAssertEqual(en.clipCharacters(12), "12 chars")
        XCTAssertEqual(ru.clipCharacters(12), "Символов: 12")
    }

    func testLocalizationForNewModules() {
        let ru = PlannerStrings(language: .ru)
        let en = PlannerStrings(language: .en)
        XCTAssertEqual(ru.moduleMaterials, "Материалы")
        XCTAssertEqual(en.moduleMaterials, "Materials")
        XCTAssertEqual(ru.materialsCategoryTheory, "Подготовка к теории")
        XCTAssertEqual(en.materialsCategoryTheory, "Theory prep")
        XCTAssertEqual(ru.moduleFocus, "Фокус")
        XCTAssertEqual(en.moduleNotes, "Notes")
        XCTAssertEqual(ru.materialsAdded("Физика"), "Папка подключена: Физика")
        XCTAssertEqual(en.focusCycle(2, of: 4), "Session 2 of 4")
        XCTAssertEqual(MaterialCategory.theory.displayTitle(for: .ru), "Подготовка к теории")
        XCTAssertEqual(MaterialCategory.theory.displayTitle(for: .en), "Theory prep")
        XCTAssertEqual(ru.homeToday, "План на сегодня")
        XCTAssertEqual(en.scheduleTitle, "Class timetable")
        XCTAssertEqual(ru.scheduleTimeRange("09:00", "10:30"), "09:00–10:30")
        XCTAssertEqual(en.sectionMenu, "Sections")
    }
}
