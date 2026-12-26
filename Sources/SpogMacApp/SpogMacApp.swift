import Foundation
#if canImport(SwiftUI)
import SwiftUI
import AppKit
import UniformTypeIdentifiers
import SpogMacCore

private enum PlannerFilter: Hashable {
    case next7
    case all
}

enum AppSection: Hashable {
    case home
    case planner
    case focus
    case notes
    case materials
    case work
    case clipboard
    case atmosphere
    case radio
    case teachers
    case displays
    case mirror
    case photo
    case video
    case assistant
    case settings
    case guide
}

private enum PlannerTab: Hashable {
    case tasks
    case schedule
}

private enum WorkTab: Hashable {
    case overview
    case items
    case comments
}

private enum FocusTab: Hashable {
    case focus
    case timer
    case eyeRest
}

private enum SpogFormat {
    static func time(_ minutes: Int) -> String {
        let clamped = min(max(minutes, 0), 24 * 60)
        return String(format: "%02d:%02d", clamped / 60, clamped % 60)
    }

    static func dateTime(_ date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let hasTime = (components.hour ?? 0) != 0 || (components.minute ?? 0) != 0
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = hasTime ? .short : .none
        return formatter.string(from: date)
    }

    static func hasClockTime(_ date: Date, calendar: Calendar = .current) -> Bool {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 0) != 0 || (components.minute ?? 0) != 0
    }

    static func minutes(of date: Date, calendar: Calendar = .current) -> Int {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }
}

private struct TodayEntry: Identifiable {
    enum Kind {
        case task(StudyTask)
        case meeting(ClassMeeting)
    }

    let id: String
    let minutes: Int
    let kind: Kind
}

private struct MaterialEntry: Identifiable, Hashable {
    let url: URL
    let isDirectory: Bool
    var size: Int64? = nil
    var modified: Date? = nil
    var id: String { url.path }
    var name: String { url.lastPathComponent }
}

@main
struct SpogMacApp: App {
    @State private var planner: SemesterPlanner
    @State private var teacherJournal: TeacherJournal
    @State private var settings: AppSettings
    @State private var notes: NotesCollection
    @State private var materials: MaterialsLibrary
    @State private var focusSession: FocusSession
    @State private var completedFocusSessions: Int
    @State private var focusHistory: FocusHistory
    @State private var focusTaskID: UUID?
    @State private var focusMessage: String?
    @State private var focusTab: FocusTab = .focus
    @State private var countdown: CountdownTimer
    @State private var countdownMinutes: Int = 25
    @State private var countdownMessage: String?
    @State private var breakReminder: BreakReminder
    @State private var warmUpReminder: WarmUpReminder
    @State private var selectedSection: AppSection = .home
    @StateObject private var clipboard: ClipboardSession
    @StateObject private var atmosphere: AtmospherePlayer
    @StateObject private var notch = NotchController()
    @StateObject private var radio: RadioPlayer
    @StateObject private var assistant: AssistantStore
    @StateObject private var assistantOrb = AssistantOrbController()
    @StateObject private var mirror = MirrorController()
    @AppStorage("spog.showDailyQuote") private var showDailyQuote = true
    @State private var showStudyOverview = false
    @State private var quickNoteText = ""
    @State private var quickNoteMessage: String?

    // Planner form state
    @State private var course = ""
    @State private var title = ""
    @State private var kind: AssessmentKind = .exam
    @State private var dueDate = Date()
    @State private var selectedFilter: PlannerFilter? = .next7
    @State private var editingTask: StudyTask?
    @State private var taskPendingDeletion: StudyTask?
    @State private var plannerMessage: String?
    @State private var plannerIsError = false
    @State private var plannerSaveBlocked = false
    @State private var plannerSearch = ""
    @State private var plannerTab: PlannerTab = .tasks

    // Schedule state
    @State private var schedule: ClassSchedule
    @State private var classCourse = ""
    @State private var classRoom = ""
    @State private var classNote = ""
    @State private var classWeekday: Weekday = Weekday.today()
    @State private var classStartDate: Date
    @State private var classEndDate: Date
    @State private var editingClass: ClassMeeting?
    @State private var classPendingDeletion: ClassMeeting?
    @State private var scheduleMessage: String?
    @State private var scheduleIsError = false

    // Notes state
    @State private var selectedNoteID: UUID?
    @State private var noteSearch = ""
    @State private var noteTitle = ""
    @State private var noteBody = ""
    @State private var notePendingDeletion: Note?
    @State private var noteMessage: String?
    @State private var noteIsError = false
    @State private var noteTagFilter: String?
    @State private var noteTagDraft = ""

    // Materials state
    @State private var selectedMaterialID: UUID?
    @State private var materialEntries: [MaterialEntry] = []
    @State private var materialEntriesError: String?
    @State private var materialMessage: String?
    @State private var materialIsError = false
    @State private var renameMaterialID: UUID?
    @State private var renameMaterialName = ""
    @State private var materialFilter: MaterialCategory?
    @State private var isDroppingMaterials = false

    // Work state
    @State private var work: WorkLibrary
    @State private var selectedWorkItemID: UUID?
    @State private var workTab: WorkTab = .overview
    @State private var workMessage: String?
    @State private var workIsError = false
    @State private var confirmDeleteAllWork = false
    @State private var workName = ""

    // Displays state
    @State private var displayPresets: DisplayPresetLibrary
    @State private var displayPresetName = ""
    @State private var displayMessage: String?
    @State private var displayIsError = false
    @State private var workHasDeadline = false
    @State private var workDeadline = Date()
    @State private var workCommentDrafts: [UUID: String] = [:]

    // Settings state
    @State private var settingsMessage: String?
    @State private var settingsIsError = false
    @State private var confirmDeleteAll = false
    @State private var pendingImportBackup: SpogBackup?
    @State private var pendingNotesImport: NotesCollection?
    @State private var pendingScheduleImport: ClassSchedule?
    @State private var sidebarWidth: Int = 232
    @State private var sidebarPosition: LayoutPreset = .defaultLayout
    @Namespace private var navNamespace
    @State private var breathPhase = false
    @State private var showCommandPalette = false
    @State private var showHomeCustomize = false
    @State private var showEyeGuide = false
    @State private var showQuickNoteSheet = false
    @State private var homeRowHeights: [String: CGFloat] = [:]
    @State private var assistantKeyDraft = ""

    @State private var now = Date()

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    private let canSaveToStorage: Bool
    @State private var language: AppLanguage
    private var strings: PlannerStrings { PlannerStrings(language: language) }
    private let dataDirectory: URL
    private let plannerURL: URL
    private let settingsURL: URL
    private let notesURL: URL
    private let materialsURL: URL
    private let scheduleURL: URL
    private let workURL: URL
    private let displaysURL: URL
    private let focusHistoryURL: URL
    private let teachersURL: URL

    private var listAnimation: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.2)
    }

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("SpogMac", isDirectory: true)
        self.dataDirectory = dir
        let loadedSettings = AppSettingsStore.load(from: dir.appendingPathComponent("settings.json"))
        _atmosphere = StateObject(wrappedValue: AtmospherePlayer(storeURL: dir.appendingPathComponent("atmosphere.json")))
        _assistant = StateObject(wrappedValue: AssistantStore(historyURL: dir.appendingPathComponent("assistant.json")))
        _radio = StateObject(wrappedValue: RadioPlayer(settings: loadedSettings.radio))
        _language = State(initialValue: loadedSettings.language ?? AppLanguage.current)
        self.plannerURL = dir.appendingPathComponent("planner.json")
        self.settingsURL = dir.appendingPathComponent("settings.json")
        self.notesURL = dir.appendingPathComponent("notes.json")
        self.materialsURL = dir.appendingPathComponent("materials.json")
        self.scheduleURL = dir.appendingPathComponent("schedule.json")
        self.workURL = dir.appendingPathComponent("work.json")
        self.displaysURL = dir.appendingPathComponent("displays.json")
        self.focusHistoryURL = dir.appendingPathComponent("focus-history.json")
        self.teachersURL = dir.appendingPathComponent("teachers.json")
        _teacherJournal = State(initialValue: TeacherStore.load(from: dir.appendingPathComponent("teachers.json")))

        let loadedSchedule = ScheduleStore.load(from: dir.appendingPathComponent("schedule.json"))
        _schedule = State(initialValue: loadedSchedule)

        let calendar = Calendar.current
        let defaultStart = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
        let defaultEnd = calendar.date(bySettingHour: 10, minute: 30, second: 0, of: Date()) ?? Date()
        _classStartDate = State(initialValue: defaultStart)
        _classEndDate = State(initialValue: defaultEnd)

        let loadedPlanner = SemesterPlannerStore.loadResult(from: dir.appendingPathComponent("planner.json"), locale: Locale.current)
        _planner = State(initialValue: loadedPlanner.planner)
        _plannerMessage = State(initialValue: loadedPlanner.warning)
        _plannerIsError = State(initialValue: loadedPlanner.warning != nil)
        _plannerSaveBlocked = State(initialValue: !loadedPlanner.canOverwriteStorage)
        self.canSaveToStorage = loadedPlanner.canOverwriteStorage

        _settings = State(initialValue: loadedSettings)
        let clipboardSession = ClipboardSession()
        clipboardSession.retentionHours = loadedSettings.clipboard.retentionHours
        clipboardSession.enable(loadedSettings.clipboard.isEnabled)
        _clipboard = StateObject(wrappedValue: clipboardSession)
        _focusSession = State(initialValue: FocusSession(settings: loadedSettings.focus))
        _breakReminder = State(initialValue: BreakReminder(settings: loadedSettings.breakReminder))
        _warmUpReminder = State(initialValue: WarmUpReminder(settings: loadedSettings.warmUp))
        let savedCountdownMinutes = UserDefaults.standard.integer(forKey: "spog.countdownMinutes")
        let countdownMinutes = savedCountdownMinutes > 0 ? min(max(savedCountdownMinutes, 1), 180) : 25
        _countdownMinutes = State(initialValue: countdownMinutes)
        _countdown = State(initialValue: CountdownTimer(totalSeconds: countdownMinutes * 60))

        let loadedNotes = NotesStore.load(from: dir.appendingPathComponent("notes.json"))
        _notes = State(initialValue: loadedNotes)
        _selectedNoteID = State(initialValue: loadedNotes.notes.first?.id)
        if let first = loadedNotes.notes.first {
            _noteTitle = State(initialValue: first.title)
            _noteBody = State(initialValue: first.body)
        }

        let loadedMaterials = MaterialsStore.load(from: dir.appendingPathComponent("materials.json"))
        _materials = State(initialValue: loadedMaterials)
        _selectedMaterialID = State(initialValue: loadedMaterials.folders.first?.id)

        let loadedWork = WorkStore.load(from: dir.appendingPathComponent("work.json"))
        _work = State(initialValue: loadedWork)
        _selectedWorkItemID = State(initialValue: loadedWork.items.first?.id)

        _displayPresets = State(initialValue: DisplayPresetStore.load(from: dir.appendingPathComponent("displays.json")))

        let loadedFocusHistory = FocusHistoryStore.load(from: dir.appendingPathComponent("focus-history.json"))
        _focusHistory = State(initialValue: loadedFocusHistory)
        let storedFocusSessions = UserDefaults.standard.integer(forKey: "spog.completedFocusSessions")
        _completedFocusSessions = State(initialValue: max(storedFocusSessions, loadedFocusHistory.totalSessions))
        _sidebarWidth = State(initialValue: loadedSettings.layout.sidebarWidth)
        _sidebarPosition = State(initialValue: loadedSettings.layout.sidebarPosition)
    }

    private var priorityTasks: [StudyTask] {
        planner.priorityTasks(from: Date())
    }

    private var doneCount: Int {
        planner.tasks.filter { $0.status == .done }.count
    }

    private var overdueCount: Int {
        let today = Calendar.current.startOfDay(for: Date())
        return planner.tasks.filter { $0.status != .done && $0.dueDate < today }.count
    }

    private var progress: Double {
        guard !planner.tasks.isEmpty else { return 0 }
        return Double(doneCount) / Double(planner.tasks.count)
    }

    private var pendingTaskCount: Int {
        planner.tasks.filter { $0.status != .done }.count
    }

    private var activeFocusTasks: [StudyTask] {
        planner.tasks
            .filter { $0.status != .done }
            .sorted { $0.dueDate < $1.dueDate }
    }

    private var selectedFocusTask: StudyTask? {
        guard let focusTaskID else { return nil }
        return planner.tasks.first { $0.id == focusTaskID }
    }

    private var shortDateLine: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language == .ru ? "ru_RU" : "en_US")
        formatter.setLocalizedDateFormatFromTemplate("EEEE, d MMMM")
        let text = formatter.string(from: now)
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    private func openMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { $0.canBecomeMain && $0.title == strings.windowTitle }) {
            window.makeKeyAndOrderFront(nil)
        } else if let window = NSApp.windows.first(where: { $0.canBecomeMain }) {
            window.makeKeyAndOrderFront(nil)
        }
    }

    private func newTaskFromHome() {
        plannerTab = .tasks
        selectedSection = .planner
    }

    private func closeMenuBarPanel() {
        for window in NSApp.windows {
            let typeName = String(describing: type(of: window))
            let className = window.className
            if typeName.contains("MenuBar") || className.contains("MenuBar") || typeName.contains("StatusBar") || className.contains("StatusBar") {
                window.orderOut(nil)
            }
        }
    }

    private func openSectionFromMenu(_ section: AppSection) {
        closeMenuBarPanel()
        selectedSection = section
        openMainWindow()
    }

    private func completeTask(_ id: UUID) {
        planner.setStatus(taskID: id, status: .done)
        savePlanner()
    }

    private func addQuickNote(_ raw: String) -> String? {
        let body = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return nil }
        do {
            var updated = notes
            _ = try updated.addValidated(title: "", body: body, isQuick: true)
            try NotesStore.save(updated, to: notesURL)
            notes = updated
            return nil
        } catch {
            return strings.genericError(error.localizedDescription)
        }
    }

    private var newValueHint: String {
        strings.settingsLanguageHint
    }

    /// Restrained app accent (soft sky). The user's chosen palette is reserved for the notch.
    private var accentColor: Color {
        SpogTheme.accent
    }

    private var notchAccent: Color {
        settings.accentPalette.color
    }

    private var preferredScheme: ColorScheme? {
        settings.appearance.colorScheme
    }

    private var appScale: CGFloat {
        CGFloat(settings.appScale.factor)
    }

    var body: some Scene {
        WindowGroup(strings.windowTitle) {
            GeometryReader { proxy in
                let scale = appScale
                let logicalSize = CGSize(
                    width: max(proxy.size.width / scale, 1),
                    height: max(proxy.size.height / scale, 1)
                )
                ZStack {
                    AppCanvasBackground(accent: accentColor)
                    switch sidebarPosition {
                case .defaultLayout, .sidebarLeft:
                    HStack(spacing: 0) {
                        sidebar
                            .frame(width: CGFloat(sidebarWidth))
                        detailPane
                    }
                case .sidebarRight:
                    HStack(spacing: 0) {
                        detailPane
                        sidebar
                            .frame(width: CGFloat(sidebarWidth))
                    }
                case .sidebarBottom:
                    VStack(spacing: 0) {
                        detailPane
                        Rectangle()
                            .fill(Color(nsColor: .separatorColor).opacity(0.6))
                            .frame(height: 0.75)
                        bottomBar
                            .frame(height: 54)
                    }
                    }
                }
                .frame(width: logicalSize.width, height: logicalSize.height, alignment: .topLeading)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .clipped()
                .tint(accentColor)
                .onAppear {
                    breathPhase = true
                    startNotch()
                    startAssistant()
                    startMirror()
                    radio.language = language
                    radio.onSettingsChange = { updated in
                        guard settings.radio != updated else { return }
                        settings.radio = updated
                        saveSettings()
                    }
                    clipboard.onSettingsChange = { enabled, retentionHours in
                        let updated = ClipboardSettings(isEnabled: enabled, retentionHours: retentionHours)
                        guard settings.clipboard != updated else { return }
                        settings.clipboard = updated
                        saveSettings()
                    }
                }
                .onChange(of: language) { _ in
                    syncAssistant()
                    syncMirror()
                    radio.language = language
                }
                .onChange(of: settings.accentPalette) { _ in
                    syncNotchData()
                }
            }
            .ignoresSafeArea()
            .preferredColorScheme(preferredScheme)
            .frame(minWidth: 980 * appScale, minHeight: 640 * appScale)
            .sheet(item: $editingTask) { task in
                EditTaskSheet(
                    task: task,
                    language: language,
                    strings: strings,
                    onSave: { updated in
                        editingTask = nil
                        updateTask(updated)
                    },
                    onCancel: { editingTask = nil }
                )
            }
            .sheet(
                isPresented: Binding(
                    get: { renameMaterialID != nil },
                    set: { if !$0 { renameMaterialID = nil } }
                )
            ) {
                RenameMaterialSheet(
                    strings: strings,
                    name: $renameMaterialName,
                    onSave: saveMaterialRename,
                    onCancel: { renameMaterialID = nil }
                )
            }
            .sheet(isPresented: $showCommandPalette) {
                CommandPaletteView(
                    language: language,
                    items: buildPaletteItems(),
                    onClose: { showCommandPalette = false }
                )
            }
            .sheet(isPresented: $showHomeCustomize) {
                HomeCustomizeSheet(
                    layout: $settings.home,
                    language: language,
                    isAvailable: { visibleHomePanels.contains($0) },
                    onChange: { saveSettings() },
                    onClose: { showHomeCustomize = false }
                )
            }
            .sheet(isPresented: $showEyeGuide) {
                EyeGuideSheet(
                    language: language,
                    onClose: { showEyeGuide = false },
                    onFinished: {
                        if settings.warmUp.isEnabled && warmUpReminder.isDue {
                            warmUpReminder.dismiss()
                        }
                    }
                )
            }
            .sheet(isPresented: $showQuickNoteSheet) {
                QuickNoteSheet(
                    language: language,
                    recent: Array(notes.quickNotes.prefix(5)),
                    onSave: { addQuickNote($0) },
                    onOpenNote: { note in
                        showQuickNoteSheet = false
                        noteSearch = ""
                        noteTagFilter = nil
                        selectedNoteID = note.id
                        loadSelectedNote(note.id)
                        selectedSection = .notes
                    },
                    onDelete: { note in
                        if notes.remove(id: note.id) { saveNotes() }
                    },
                    onClose: { showQuickNoteSheet = false }
                )
            }
            .alert(
                strings.deleteConfirmTitle,
                isPresented: Binding(
                    get: { taskPendingDeletion != nil },
                    set: { if !$0 { taskPendingDeletion = nil } }
                ),
                presenting: taskPendingDeletion
            ) { task in
                Button(strings.deleteButton, role: .destructive) {
                    taskPendingDeletion = nil
                    deleteTask(task)
                }
                Button(strings.cancelButton, role: .cancel) {
                    taskPendingDeletion = nil
                }
            } message: { task in
                Text(strings.deleteConfirmMessage(course: task.course, title: task.title))
            }
            .alert(
                strings.notesDeleteConfirmTitle,
                isPresented: Binding(
                    get: { notePendingDeletion != nil },
                    set: { if !$0 { notePendingDeletion = nil } }
                ),
                presenting: notePendingDeletion
            ) { note in
                Button(strings.deleteButton, role: .destructive) {
                    notePendingDeletion = nil
                    deleteNote(note)
                }
                Button(strings.cancelButton, role: .cancel) {
                    notePendingDeletion = nil
                }
            } message: { note in
                Text(strings.notesDeleteConfirmMessage(note.effectiveTitle.isEmpty ? strings.notesUntitled : note.effectiveTitle))
            }
            .alert(
                strings.materialsRemoveConfirmTitle,
                isPresented: Binding(
                    get: { materialPendingRemoval != nil },
                    set: { if !$0 { materialPendingRemoval = nil } }
                ),
                presenting: materialPendingRemoval
            ) { folder in
                Button(strings.deleteButton, role: .destructive) {
                    materialPendingRemoval = nil
                    removeMaterial(folder)
                }
                Button(strings.cancelButton, role: .cancel) {
                    materialPendingRemoval = nil
                }
            } message: { folder in
                Text(strings.materialsRemoveConfirmMessage(folder.name))
            }
            .alert(
                strings.scheduleDeleteConfirmTitle,
                isPresented: Binding(
                    get: { classPendingDeletion != nil },
                    set: { if !$0 { classPendingDeletion = nil } }
                ),
                presenting: classPendingDeletion
            ) { meeting in
                Button(strings.deleteButton, role: .destructive) {
                    classPendingDeletion = nil
                    deleteClass(meeting)
                }
                Button(strings.cancelButton, role: .cancel) {
                    classPendingDeletion = nil
                }
            } message: { meeting in
                Text(strings.scheduleDeleteConfirmMessage(meeting.course))
            }
            .alert(
                strings.settingsImportConfirmTitle,
                isPresented: Binding(
                    get: { pendingImportBackup != nil },
                    set: { if !$0 { pendingImportBackup = nil } }
                ),
                presenting: pendingImportBackup
            ) { backup in
                Button(strings.settingsImportBackup) {
                    pendingImportBackup = nil
                    importBackup(backup)
                }
                Button(strings.cancelButton, role: .cancel) {
                    pendingImportBackup = nil
                }
            } message: { _ in
                Text(strings.settingsImportConfirmMessage)
            }
            .alert(utilityText("Импортировать заметки?", "Import notes?"), isPresented: Binding(
                get: { pendingNotesImport != nil },
                set: { if !$0 { pendingNotesImport = nil } }
            )) {
                Button(utilityText("Объединить", "Merge")) {
                    if let incoming = pendingNotesImport { importNotes(incoming) }
                    pendingNotesImport = nil
                }
                Button(strings.cancelButton, role: .cancel) { pendingNotesImport = nil }
            } message: {
                Text(utilityText("При совпадении ID сохранится более свежая заметка.", "For matching IDs, the newer note is kept."))
            }
            .alert(utilityText("Заменить расписание?", "Replace schedule?"), isPresented: Binding(
                get: { pendingScheduleImport != nil },
                set: { if !$0 { pendingScheduleImport = nil } }
            )) {
                Button(utilityText("Заменить", "Replace"), role: .destructive) {
                    if let incoming = pendingScheduleImport { importSchedule(incoming) }
                    pendingScheduleImport = nil
                }
                Button(strings.cancelButton, role: .cancel) { pendingScheduleImport = nil }
            }
            .alert(
                strings.settingsDeleteConfirmTitle,
                isPresented: $confirmDeleteAll
            ) {
                Button(strings.deleteButton, role: .destructive) {
                    deleteAllData()
                }
                Button(strings.cancelButton, role: .cancel) {}
            } message: {
                Text(strings.settingsDeleteConfirmMessage)
            }
            .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
                now = Date()
                tickFocusTimer()
                tickTimers()
                clipboard.tick()
                atmosphere.tick()
                radio.tick()
                syncNotchData()
            }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1120, height: 740)
        .defaultPosition(.center)
        .windowResizability(.contentMinSize)
        .commands {
            CommandMenu(strings.sectionMenu) {
                Button(utilityText("Быстрый поиск…", "Quick search…")) {
                    showCommandPalette = true
                }
                .keyboardShortcut("k", modifiers: .command)
                Divider()
                commandButton(.openHome, title: strings.moduleHome)
                commandButton(.openPlanner, title: strings.modulePlanner, module: .planner)
                commandButton(.openFocus, title: strings.moduleFocus, module: .focus)
                commandButton(.openNotes, title: strings.moduleNotes, module: .notes)
                commandButton(.openMaterials, title: strings.moduleMaterials, module: .materials)
                Divider()
                Button(utilityText("Быстрая заметка…", "Quick note…")) {
                    showQuickNoteSheet = true
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                Button(utilityText("Показать чёлку", "Show notch")) {
                    notch.expandOnCurrentScreen()
                }
                .keyboardShortcut("n", modifiers: [.command, .option])
                Button(utilityText("Помощник", "Assistant")) {
                    selectedSection = .assistant
                    openMainWindow()
                }
                .keyboardShortcut("j", modifiers: [.command, .option])
                Button(utilityText("Зеркальце", "Mirror")) {
                    selectedSection = .mirror
                    openMainWindow()
                }
                .keyboardShortcut("m", modifiers: [.command, .option])
                Divider()
                Button(utilityText("Увеличить масштаб", "Zoom in")) {
                    if let larger = settings.appScale.larger { setAppScale(larger) }
                }
                .keyboardShortcut("+", modifiers: .command)
                .disabled(settings.appScale.larger == nil)
                Button(utilityText("Уменьшить масштаб", "Zoom out")) {
                    if let smaller = settings.appScale.smaller { setAppScale(smaller) }
                }
                .keyboardShortcut("-", modifiers: .command)
                .disabled(settings.appScale.smaller == nil)
                Button(utilityText("Обычный масштаб", "Actual size")) {
                    setAppScale(.standard)
                }
                .keyboardShortcut("0", modifiers: .command)
                .disabled(settings.appScale == .standard)
                Divider()
                commandButton(.newTask, title: strings.commandNewTask, module: .planner)
                commandButton(.newNote, title: strings.commandNewNote, module: .notes)
                commandButton(.toggleFocus, title: strings.commandToggleFocus, module: .focus)
                Divider()
                commandButton(.openSettings, title: strings.moduleSettings)
            }
            CommandGroup(replacing: .help) {
                Button(strings.moduleGuide) {
                    selectedSection = .guide
                }
            }
        }

        MenuBarExtra {
            MenuBarMiniApp(
                focusSession: $focusSession,
                focusTask: selectedFocusTask,
                countdown: $countdown,
                breakReminder: $breakReminder,
                warmUp: $warmUpReminder,
                eyeRestEnabled: settings.isEnabled(.focus) && settings.breakReminder.isEnabled,
                atmosphere: atmosphere,
                clipboard: clipboard,
                upcomingTasks: Array(priorityTasks.prefix(3)),
                notesCount: notes.notes.count,
                language: language,
                onCompleteTask: { id in
                    completeTask(id)
                },
                onQuickNote: { body in
                    addQuickNote(body)
                },
                onOpen: { section in
                    openSectionFromMenu(section)
                },
                onOpenFocusTab: { tab in
                    focusTab = tab
                    openSectionFromMenu(.focus)
                },
                onOpenWarmUpGuide: {
                    closeMenuBarPanel()
                    focusTab = .eyeRest
                    selectedSection = .focus
                    showEyeGuide = true
                    openMainWindow()
                },
                onToggleClipboard: { enabled in
                    clipboard.enable(enabled)
                },
                onSetLanguage: { newValue in
                    guard newValue != language else { return }
                    language = newValue
                    settings.language = newValue
                    saveSettings()
                }
            )
        } label: {
            HStack(spacing: 5) {
                if atmosphere.playing {
                    Image(systemName: "waveform")
                }
                if radio.isPlaying {
                    Image(systemName: "dot.radiowaves.left.and.right")
                }
                if focusSession.isRunning {
                    Image(systemName: "timer")
                    Text(formattedTime(focusSession.remainingSeconds))
                        .monospacedDigit()
                } else if countdown.isRunning {
                    Image(systemName: "hourglass")
                    Text(formattedTime(countdown.remainingSeconds))
                        .monospacedDigit()
                } else if settings.isEnabled(.focus) && settings.warmUp.isEnabled && warmUpReminder.isDue {
                    Image(systemName: "figure.cooldown")
                } else if settings.isEnabled(.focus) && settings.breakReminder.isEnabled && breakReminder.isDue {
                    Image(systemName: "eye.fill")
                } else {
                    Image(systemName: "timer.circle")
                }
            }
        }
        .menuBarExtraStyle(.window)
    }

    @ViewBuilder
    private func commandButton(_ command: AppCommand, title: String, module: AppModule? = nil) -> some View {
        let button = Button(title) {
            perform(command)
        }
        .disabled(module.map { !settings.isEnabled($0) } ?? false)

        if let binding = settings.shortcuts.binding(for: command) {
            button.keyboardShortcut(keyEquivalent(for: binding), modifiers: eventModifiers(for: binding))
        } else {
            button
        }
    }

    private func keyEquivalent(for binding: ShortcutBinding) -> KeyEquivalent {
        if let character = binding.key.first, binding.key.count == 1 {
            return KeyEquivalent(character)
        }
        return KeyEquivalent(Character(" "))
    }

    private func eventModifiers(for binding: ShortcutBinding) -> EventModifiers {
        var modifiers: EventModifiers = []
        for modifier in binding.modifiers {
            switch modifier {
            case .command: modifiers.insert(.command)
            case .option: modifiers.insert(.option)
            case .control: modifiers.insert(.control)
            case .shift: modifiers.insert(.shift)
            }
        }
        return modifiers
    }

    private func buildPaletteItems() -> [PaletteItem] {
        var items: [PaletteItem] = []
        let sectionCategory = utilityText("Раздел", "Section")
        let actionCategory = utilityText("Действие", "Action")
        let taskCategory = utilityText("Задача", "Task")
        let noteCategory = utilityText("Заметка", "Note")
        let materialCategory = utilityText("Материал", "Material")
        let workCategory = utilityText("Работа", "Work")

        func addSection(_ title: String, _ subtitle: String, _ icon: String, _ action: @escaping () -> Void) {
            items.append(
                PaletteItem(
                    id: "section-\(items.count)",
                    icon: icon,
                    title: title,
                    subtitle: subtitle,
                    category: sectionCategory,
                    action: action
                )
            )
        }

        addSection(strings.moduleHome, utilityText("Обзор дня и сводка", "Daily overview"), "house.fill") {
            selectedSection = .home
        }
        addSection(utilityText("Помощник", "Assistant"), utilityText("ИИ-помощник: вопросы, планы, объяснения", "AI helper: questions, plans, explanations"), "sparkles") {
            selectedSection = .assistant
        }
        if settings.isEnabled(.planner) {
            addSection(strings.modulePlanner, utilityText("Задания, дедлайны и расписание", "Tasks, deadlines and schedule"), "graduationcap.fill") {
                selectedSection = .planner
            }
        }
        if settings.isEnabled(.focus) {
            addSection(strings.moduleFocus, strings.focusSubtitle, "timer") {
                selectedSection = .focus
            }
        }
        if settings.isEnabled(.notes) {
            addSection(strings.moduleNotes, utilityText("Заметки и теги", "Notes and tags"), "note.text") {
                selectedSection = .notes
            }
        }
        if settings.isEnabled(.materials) {
            addSection(strings.moduleMaterials, utilityText("Папки с файлами", "File folders"), "folder.fill") {
                selectedSection = .materials
            }
        }
        if settings.isEnabled(.work) {
            addSection(strings.moduleWork, strings.workSubtitle, "briefcase.fill") {
                selectedSection = .work
            }
        }
        addSection(strings.moduleClipboard, utilityText("История буфера", "Clipboard history"), "doc.on.clipboard") {
            selectedSection = .clipboard
        }
        addSection(utilityText("Атмосфера", "Atmosphere"), utilityText("Звуки и музыка", "Sounds and music"), "waveform") {
            selectedSection = .atmosphere
        }
        addSection(utilityText("Радио", "Radio"), utilityText("Онлайн-станции: учёба, работа, кодинг, отдых, бодрое", "Online stations: study, work, coding, chill, upbeat"), "dot.radiowaves.left.and.right") {
            selectedSection = .radio
        }
        addSection(utilityText("Зеркальце", "Mirror"), utilityText("Предпросмотр камеры только по нажатию", "Camera preview only on demand"), "camera.fill") {
            selectedSection = .mirror
        }
        addSection(utilityText("Фото", "Photo"), utilityText("Кадрирование и размер без сети", "Crop and resize offline"), "photo.on.rectangle.angled") {
            selectedSection = .photo
        }
        addSection(utilityText("Видео", "Video"), utilityText("Обрезка начала и конца без сети", "Trim start and end offline"), "film.stack") {
            selectedSection = .video
        }
        addSection(utilityText("Преподавателям", "For teachers"), utilityText("Группы и задания: сроки, баллы, черновики", "Groups and assignments: due dates, points, drafts"), "person.2.fill") {
            selectedSection = .teachers
        }
        if settings.isEnabled(.displays) {
            addSection(strings.moduleDisplays, utilityText("Пресеты расстановки", "Display presets"), "display") {
                selectedSection = .displays
            }
        }
        addSection(strings.moduleSettings, utilityText("Внешний вид, язык и модули", "Appearance, language and modules"), "gearshape.fill") {
            selectedSection = .settings
        }
        addSection(strings.moduleGuide, utilityText("Подсказки и сочетания", "Tips and shortcuts"), "questionmark.circle") {
            selectedSection = .guide
        }

        items.append(
            PaletteItem(
                id: "action-new-note",
                icon: "square.and.pencil",
                title: strings.commandNewNote,
                subtitle: utilityText("Создать заметку и открыть её", "Create and open a note"),
                category: actionCategory
            ) {
                selectedSection = .notes
                createNote()
            }
        )
        items.append(
            PaletteItem(
                id: "action-quick-note",
                icon: "bolt.fill",
                title: utilityText("Быстрая заметка…", "Quick note…"),
                subtitle: utilityText("Записать мысль в одно окно (⇧⌘N)", "Capture a thought in a small window (⇧⌘N)"),
                category: actionCategory
            ) {
                showQuickNoteSheet = true
            }
        )
        items.append(
            PaletteItem(
                id: "action-warmup-guide",
                icon: "figure.cooldown",
                title: utilityText("Разминка и зарядка для глаз", "Warm-up & eye exercises"),
                subtitle: utilityText("Открыть тренажёр с таймером", "Open the timed trainer"),
                category: actionCategory
            ) {
                showEyeGuide = true
            }
        )
        items.append(
            PaletteItem(
                id: "action-home-panels",
                icon: "slider.horizontal.3",
                title: utilityText("Настроить панели главной", "Customize home panels"),
                subtitle: utilityText("Порядок и видимость карточек", "Reorder and hide cards"),
                category: actionCategory
            ) {
                selectedSection = .home
                showHomeCustomize = true
            }
        )
        items.append(
            PaletteItem(
                id: "action-focus-toggle",
                icon: focusSession.isRunning ? "pause.fill" : "play.fill",
                title: focusSession.isRunning ? strings.focusPause : (focusSession.remainingSeconds < focusSession.totalSeconds ? strings.focusResume : strings.focusStart),
                subtitle: utilityText("Управление фокус-таймером", "Control the focus timer"),
                category: actionCategory
            ) {
                selectedSection = .focus
                focusTab = .focus
                if focusSession.isRunning {
                    focusSession.pause()
                } else {
                    focusSession.start()
                }
            }
        )
        items.append(
            PaletteItem(
                id: "action-atmosphere-toggle",
                icon: atmosphere.playing ? "pause.fill" : "waveform",
                title: atmosphere.playing ? utilityText("Остановить фоновый звук", "Stop background sound") : utilityText("Включить атмосферу", "Play atmosphere"),
                subtitle: utilityText("Звуки природы и музыка", "Ambient sounds and music"),
                category: actionCategory
            ) {
                selectedSection = .atmosphere
                atmosphere.toggle()
            }
        )
        if settings.isEnabled(.planner) {
            items.append(
                PaletteItem(
                    id: "action-new-task",
                    icon: "plus.circle",
                    title: strings.commandNewTask,
                    subtitle: utilityText("Открыть планер", "Open planner"),
                    category: actionCategory
                ) {
                    plannerTab = .tasks
                    selectedSection = .planner
                }
            )
        }

        if settings.isEnabled(.planner) {
            for task in planner.tasks {
                items.append(
                    PaletteItem(
                        id: "task-\(task.id.uuidString)",
                        icon: "checklist",
                        title: task.title,
                        subtitle: "\(task.course) · \(task.kind.displayTitle(for: language)) · \(SpogFormat.dateTime(task.dueDate))",
                        category: taskCategory
                    ) {
                        selectedSection = .planner
                        plannerTab = .tasks
                        editingTask = task
                    }
                )
            }
        }

        if settings.isEnabled(.notes) {
            for note in notes.notes {
                let title = note.effectiveTitle.isEmpty ? strings.notesUntitled : note.effectiveTitle
                let tags = note.tags.isEmpty ? "" : note.tags.map { "#\($0)" }.joined(separator: " ")
                let subtitle = tags.isEmpty ? String(note.body.prefix(70)) : tags
                items.append(
                    PaletteItem(
                        id: "note-\(note.id.uuidString)",
                        icon: "note.text",
                        title: title,
                        subtitle: subtitle,
                        category: noteCategory
                    ) {
                        noteSearch = ""
                        noteTagFilter = nil
                        selectedSection = .notes
                        selectedNoteID = note.id
                        loadSelectedNote(note.id)
                    }
                )
            }
        }

        if settings.isEnabled(.materials) {
            for folder in materials.folders {
                items.append(
                    PaletteItem(
                        id: "material-\(folder.id.uuidString)",
                        icon: "folder.fill",
                        title: folder.name,
                        subtitle: folder.path,
                        category: materialCategory
                    ) {
                        selectedSection = .materials
                        selectedMaterialID = folder.id
                        loadMaterialEntries(folder.id)
                    }
                )
            }
        }

        if settings.isEnabled(.work) {
            for item in work.items {
                let subtitle = item.deadline.map { SpogFormat.dateTime($0) } ?? ""
                items.append(
                    PaletteItem(
                        id: "work-\(item.id.uuidString)",
                        icon: "briefcase.fill",
                        title: item.name,
                        subtitle: subtitle,
                        category: workCategory
                    ) {
                        selectedSection = .work
                        selectedWorkItemID = item.id
                    }
                )
            }
        }

        return items
    }

    private func perform(_ command: AppCommand) {
        switch command {
        case .openHome:
            selectedSection = .home
        case .openPlanner:
            selectedSection = .planner
        case .openFocus:
            selectedSection = .focus
        case .openNotes:
            selectedSection = .notes
        case .openMaterials:
            selectedSection = .materials
        case .openSettings:
            selectedSection = .settings
        case .newTask:
            plannerTab = .tasks
            selectedSection = .planner
        case .newNote:
            selectedSection = .notes
            createNote()
        case .toggleFocus:
            selectedSection = .focus
            if focusSession.isRunning {
                focusSession.pause()
            } else {
                focusSession.start()
            }
        }
    }

    @State private var materialPendingRemoval: MaterialFolder?

    // MARK: - Sidebar

    private var detailPane: some View {
        detail
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .top) {
                WindowDragArea()
                    .frame(height: 24)
                    .frame(maxWidth: .infinity)
            }
    }

    private var bottomBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 3) {
                bottomNavButton(.home, title: strings.moduleHome, icon: "house.fill")
                if settings.isEnabled(.planner) {
                    bottomNavButton(.planner, title: strings.modulePlanner, icon: "graduationcap.fill")
                }
                if settings.isEnabled(.focus) {
                    bottomNavButton(.focus, title: strings.moduleFocus, icon: "timer")
                }
                if settings.isEnabled(.notes) {
                    bottomNavButton(.notes, title: strings.moduleNotes, icon: "note.text")
                }
                if settings.isEnabled(.materials) {
                    bottomNavButton(.materials, title: strings.moduleMaterials, icon: "folder.fill")
                }
                if settings.isEnabled(.work) {
                    bottomNavButton(.work, title: strings.moduleWork, icon: "briefcase.fill")
                }
                if settings.isEnabled(.displays) {
                    bottomNavButton(.displays, title: strings.moduleDisplays, icon: "display")
                }
                bottomNavButton(.clipboard, title: utilityText("Буфер обмена", "Clipboard"), icon: "doc.on.clipboard")
                bottomNavButton(.atmosphere, title: utilityText("Атмосфера", "Atmosphere"), icon: "waveform")
                bottomNavButton(.radio, title: utilityText("Радио", "Radio"), icon: "dot.radiowaves.left.and.right")
                bottomNavButton(.teachers, title: utilityText("Преподавателям", "For teachers"), icon: "person.2.fill")
                bottomNavButton(.guide, title: strings.moduleGuide, icon: "questionmark.circle.fill")
                bottomNavButton(.settings, title: strings.moduleSettings, icon: "gearshape.fill")
            }
            .padding(.horizontal, 12)
        }
        .frame(maxWidth: .infinity)
        .background(AppCanvasBackground(accent: accentColor))
    }

    private func bottomNavButton(_ section: AppSection, title: String, icon: String) -> some View {
        let isSelected = selectedSection == section
        return Button {
            if reduceMotion {
                selectedSection = section
            } else {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                    selectedSection = section
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(isSelected ? accentColor : Color.secondary)
                Text(title)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.primary : Color.primary.opacity(0.8))
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(accentColor.opacity(0.15))
                        .matchedGeometryEffect(id: "navSelection", in: navNamespace)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                BrandMark(tint: accentColor, size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Spog")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .tracking(-0.1)
                        .foregroundStyle(.primary)
                    Text(strings.sidebarTagline)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 44)
            .padding(.bottom, 15)

            Button {
                showCommandPalette = true
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text(utilityText("Поиск…", "Search…"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    Text("⌘K")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 4))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                )
                .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
            .focusable(false)
            .help(utilityText("Быстрый поиск по всему приложению (⌘K)", "Search everything (⌘K)"))

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 2) {
                    sidebarSectionLabel(strings.sidebarWorkspace)
                    navButton(.home, title: strings.moduleHome, icon: "house.fill")
                    if settings.isEnabled(.planner) {
                        navButton(
                            .planner,
                            title: strings.modulePlanner,
                            icon: "graduationcap.fill",
                            badge: pendingTaskCount > 0 ? "\(pendingTaskCount)" : nil,
                            badgeColor: overdueCount > 0 ? SpogTheme.danger : accentColor
                        )
                    }
                    if settings.isEnabled(.focus) {
                        navButton(
                            .focus,
                            title: strings.moduleFocus,
                            icon: "timer",
                            badge: focusSession.isRunning ? formattedTime(focusSession.remainingSeconds) : nil,
                            badgeColor: accentColor
                        )
                    }
                    if settings.isEnabled(.notes) {
                        navButton(
                            .notes,
                            title: strings.moduleNotes,
                            icon: "note.text",
                            badge: notes.notes.isEmpty ? nil : "\(notes.notes.count)",
                            badgeColor: accentColor
                        )
                    }
                    if settings.isEnabled(.materials) {
                        navButton(
                            .materials,
                            title: strings.moduleMaterials,
                            icon: "folder.fill",
                            badge: materials.folders.isEmpty ? nil : "\(materials.folders.count)",
                            badgeColor: accentColor
                        )
                    }
                    if settings.isEnabled(.work) {
                        navButton(
                            .work,
                            title: strings.moduleWork,
                            icon: "briefcase.fill",
                            badge: work.items.isEmpty ? nil : "\(work.items.count)",
                            badgeColor: accentColor
                        )
                    }
                    if settings.isEnabled(.displays) {
                        navButton(
                            .displays,
                            title: strings.moduleDisplays,
                            icon: "display",
                            badge: displayPresets.presets.isEmpty ? nil : "\(displayPresets.presets.count)",
                            badgeColor: accentColor
                        )
                    }

                    sidebarSectionLabel(utilityText("Инструменты", "Tools"))
                        .padding(.top, 12)
                    navButton(.clipboard, title: utilityText("Буфер обмена", "Clipboard"), icon: "doc.on.clipboard")
                    navButton(.atmosphere, title: utilityText("Атмосфера", "Atmosphere"), icon: "waveform",
                              badge: atmosphere.playing ? "♪" : nil,
                              badgeColor: accentColor)
                    navButton(.radio, title: utilityText("Радио", "Radio"), icon: "dot.radiowaves.left.and.right",
                              badge: radio.isPlaying ? "♪" : nil,
                              badgeColor: accentColor)
                    navButton(
                        .teachers,
                        title: utilityText("Преподавателям", "For teachers"),
                        icon: "person.2.fill",
                        badge: teacherJournal.groups.isEmpty ? nil : "\(teacherJournal.publishedCount)",
                        badgeColor: accentColor
                    )
                    navButton(.assistant, title: utilityText("Помощник", "Assistant"), icon: "sparkles",
                              badge: assistant.isStreaming ? "…" : nil,
                              badgeColor: accentColor)
                    navButton(.mirror, title: utilityText("Зеркальце", "Mirror"), icon: "camera.fill",
                              badge: mirror.status == .running ? "●" : nil,
                              badgeColor: SpogTheme.positive)
                    navButton(.photo, title: utilityText("Фото", "Photo"), icon: "photo.on.rectangle.angled")
                    navButton(.video, title: utilityText("Видео", "Video"), icon: "film.stack")

                    sidebarSectionLabel(strings.sidebarMore)
                        .padding(.top, 12)
                    navButton(.guide, title: strings.moduleGuide, icon: "questionmark.circle.fill")
                    navButton(.settings, title: strings.moduleSettings, icon: "gearshape.fill")
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }

            if settings.isEnabled(.focus) {
                sidebarFocusCard
                    .padding(.horizontal, 12)
                    .padding(.top, 6)
                    .padding(.bottom, 14)
            }
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background {
            SidebarCanvas()
        }
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 0.75)
                .ignoresSafeArea()
        }
    }

    private func sidebarSectionLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
    }

    private func navButton(
        _ section: AppSection,
        title: String,
        icon: String,
        badge: String? = nil,
        badgeColor: Color = .secondary
    ) -> some View {
        let isSelected = selectedSection == section
        return Button {
            if reduceMotion {
                selectedSection = section
            } else {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                    selectedSection = section
                }
            }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    .frame(width: 18)
                    .foregroundStyle(isSelected ? accentColor : Color.secondary)
                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if let badge {
                    Text(badge)
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(badgeColor)
                        .padding(.horizontal, 5.5)
                        .padding(.vertical, 1.5)
                        .background(badgeColor.opacity(0.11), in: Capsule())
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(accentColor.opacity(0.14))
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(accentColor)
                                .frame(width: 3, height: 15)
                        }
                        .matchedGeometryEffect(id: "navSelection", in: navNamespace)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(SidebarButtonStyle(isSelected: isSelected))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .focusable(false)
    }

    private var sidebarFocusCard: some View {
        HStack(spacing: 9) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.14), lineWidth: 2.5)
                Circle()
                    .trim(from: 0, to: max(focusSession.progress, 0.04))
                    .stroke(
                        SpogTheme.accent,
                        style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                Image(systemName: "bolt.fill")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(SpogTheme.accent)
            }
            .frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(focusSession.phase.displayTitle(for: language))
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
                Text(focusSession.isRunning
                     ? formattedTime(focusSession.remainingSeconds)
                     : (selectedFocusTask.map { $0.course } ?? strings.focusNoTask))
                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(focusSession.isRunning ? SpogTheme.accent : .secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button {
                if focusSession.isRunning {
                    focusSession.pause()
                } else {
                    focusSession.start()
                }
            } label: {
                Image(systemName: focusSession.isRunning ? "pause.fill" : "play.fill")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 27, height: 27)
                    .background(
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [SpogTheme.accent, SpogTheme.accentDeep],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    )
                    .shadow(color: SpogTheme.accent.opacity(0.35), radius: 5, y: 2)
            }
            .buttonStyle(.plain)
            .focusable(false)
            .help(focusSession.isRunning ? strings.focusPause : strings.focusStart)
        }
        .padding(10)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.primary.opacity(0.085), Color.primary.opacity(0.035)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.75)
        )
        .onTapGesture {
            selectedSection = .focus
        }
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        ZStack(alignment: .bottom) {
            detailContent
                .id(selectedSection)
                .transition(reduceMotion ? .identity : .opacity)
            VStack(spacing: 10) {
                if shouldShowWarmUpBanner {
                    warmUpDueBanner
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                if shouldShowEyeRestBanner {
                    eyeRestDueBanner
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 18)
        }
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.86), value: breakReminder.isDue)
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.86), value: warmUpReminder.isDue)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: selectedSection)
    }

    private var shouldShowWarmUpBanner: Bool {
        settings.isEnabled(.focus)
            && settings.warmUp.isEnabled
            && warmUpReminder.isDue
            && !(selectedSection == .focus && focusTab == .eyeRest)
    }

    private var warmUpDueBanner: some View {
        HStack(spacing: 12) {
            IconTile(systemImage: "figure.cooldown", tint: accentColor, size: 34, cornerRadius: 10)
            VStack(alignment: .leading, spacing: 1) {
                Text(utilityText("Пора размяться и дать глазам отдых", "Time for a warm-up and an eye break"))
                    .font(.system(size: 13.5, weight: .bold))
                Text(utilityText("Пара минут зарядки для глаз и тела.", "A couple of minutes of eye and body exercises."))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            Button(utilityText("Отложить", "Snooze")) {
                warmUpReminder.snooze()
            }
            .buttonStyle(SoftPillButtonStyle())
            Button(utilityText("Разминка", "Start")) {
                showEyeGuide = true
            }
            .buttonStyle(PrimaryPillButtonStyle(tint: SpogTheme.accent))
            Button(utilityText("Готово", "Done")) {
                warmUpReminder.dismiss()
            }
            .buttonStyle(SoftPillButtonStyle())
        }
        .glassCard(padding: 12, radius: 16)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.75)
        )
    }

    private var shouldShowEyeRestBanner: Bool {
        settings.isEnabled(.focus)
            && settings.breakReminder.isEnabled
            && breakReminder.isDue
            && !(selectedSection == .focus && focusTab == .eyeRest)
    }

    private var eyeRestDueBanner: some View {
        HStack(spacing: 12) {
            IconTile(systemImage: "eye.fill", tint: accentColor, size: 34, cornerRadius: 10)
            VStack(alignment: .leading, spacing: 1) {
                Text(strings.eyeRestDueTitle)
                    .font(.system(size: 13.5, weight: .bold))
                Text(strings.eyeRestDueSubtitle)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            Button(strings.eyeRestSnoozeButton) {
                breakReminder.snooze()
            }
            .buttonStyle(SoftPillButtonStyle())
            Button(strings.eyeRestDone) {
                breakReminder.dismiss()
            }
            .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))
        }
        .glassCard(padding: 12, radius: 16)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.75)
        )
    }

    @ViewBuilder
    private var detailContent: some View {
        switch selectedSection {
        case .home:
            homeView
        case .planner:
            if settings.isEnabled(.planner) {
                plannerView
            } else {
                moduleDisabledView(strings.homePlannerDisabled)
            }
        case .focus:
            if settings.isEnabled(.focus) {
                focusView
            } else {
                moduleDisabledView(strings.homeFocusDisabled)
            }
        case .notes:
            if settings.isEnabled(.notes) {
                notesView
            } else {
                moduleDisabledView(strings.homeNotesDisabled)
            }
        case .materials:
            if settings.isEnabled(.materials) {
                materialsView
            } else {
                moduleDisabledView(strings.homeMaterialsDisabled)
            }
        case .work:
            if settings.isEnabled(.work) {
                workView
            } else {
                moduleDisabledView(strings.homeWorkDisabled)
            }
        case .clipboard:
            ClipboardPanel(session: clipboard, language: language)
        case .atmosphere:
            AtmospherePanel(player: atmosphere, language: language)
        case .radio:
            RadioPanel(player: radio, language: language)
        case .teachers:
            TeachersPanel(
                journal: $teacherJournal,
                language: language,
                accent: accentColor,
                onSave: { saveTeachers($0) }
            )
        case .displays:
            if settings.isEnabled(.displays) {
                displaysView
            } else {
                moduleDisabledView(strings.homeDisplaysDisabled)
            }
        case .mirror:
            MirrorSectionView(controller: mirror, accent: accentColor)
        case .photo:
            PhotoToolsView(accent: accentColor, language: language)
        case .video:
            VideoToolsView(accent: accentColor, language: language)
        case .assistant:
            assistantView
        case .settings:
            settingsView
        case .guide:
            guideView
        }
    }

    private func moduleDisabledView(_ message: String) -> some View {
        VStack(spacing: 14) {
            IconTile(systemImage: "power", tint: accentColor, size: 52, cornerRadius: 16)
            Text(message)
                .font(.system(size: 16, weight: .semibold))
            Button(strings.homeOpenSettings) {
                selectedSection = .settings
            }
            .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func pageHeader(_ title: String, subtitle: String?) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .tracking(-0.6)
                .accessibilityAddTraits(.isHeader)
                .foregroundStyle(.primary)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var soonDeadlineTasks: [StudyTask] {
        let cutoff = now.addingTimeInterval(3 * 24 * 60 * 60)
        return planner.tasks
            .filter { $0.status != .done && $0.dueDate <= cutoff }
            .sorted { $0.dueDate < $1.dueDate }
    }

    private var deadlineWarningPanel: some View {
        let tasks = Array(soonDeadlineTasks.prefix(4))
        let hasOverdue = soonDeadlineTasks.contains { $0.dueDate < now }
        let tint: Color = hasOverdue ? SpogTheme.danger : .secondary
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(tint)
                VStack(alignment: .leading, spacing: 1) {
                    Text(strings.homeDeadlinesSoon)
                        .font(.system(size: 14, weight: .bold))
                    Text(hasOverdue ? strings.homeDeadlinesSoonOverdue : strings.homeDeadlinesSoonSub)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Button(strings.homeOpenPlanner) {
                    selectedSection = .planner
                    plannerTab = .tasks
                }
                .buttonStyle(SoftPillButtonStyle())
            }
            VStack(spacing: 6) {
                ForEach(tasks) { task in
                    let phrase = duePhrase(for: task.dueDate, now: now, strings: strings)
                    HStack(spacing: 8) {
                        Circle()
                            .fill(phrase.color)
                            .frame(width: 6, height: 6)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(task.title)
                                .font(.system(size: 12.5, weight: .semibold))
                                .lineLimit(1)
                            Text(task.course)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        TagChip(text: phrase.text, color: phrase.color)
                        Button {
                            planner.setStatus(taskID: task.id, status: .done)
                            savePlanner()
                        } label: {
                            Label(strings.focusMarkDone, systemImage: "checkmark")
                                .labelStyle(.iconOnly)
                        }
                        .buttonStyle(SoftPillButtonStyle())
                        .help(strings.focusMarkDone)
                    }
                    .padding(.vertical, 3)
                    if task.id != tasks.last?.id {
                        Divider().opacity(0.5)
                    }
                }
            }
        }
        .glassCard(padding: 14, radius: 16)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(tint.opacity(0.35), lineWidth: 1)
        )
    }

    // MARK: - Home

    private var homeView: some View {
        let anyModuleEnabled = AppModule.allCases.contains { settings.isEnabled($0) }
        let visiblePanels = visibleHomePanels
        return GeometryReader { proxy in
            let inset: CGFloat = proxy.size.width < 700 ? 18 : 32
            let contentWidth = max(min(proxy.size.width, 1120) - 2 * inset, 1)
            let rows = homePanelRows(visiblePanels, width: contentWidth)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    homeHero(width: contentWidth)

                    if !anyModuleEnabled {
                        VStack(spacing: 14) {
                            IconTile(systemImage: "square.grid.2x2", tint: accentColor, size: 52, cornerRadius: 16)
                            Text(strings.homeNoModulesTitle)
                                .font(.system(size: 16, weight: .semibold))
                            Text(strings.homeNoModulesSubtitle)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            Button(strings.homeOpenSettings) {
                                selectedSection = .settings
                            }
                            .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))
                        }
                        .frame(maxWidth: .infinity)
                        .glassCard(padding: 28)
                    } else if visiblePanels.isEmpty {
                        VStack(spacing: 12) {
                            IconTile(systemImage: "rectangle.3.group", tint: accentColor, size: 46, cornerRadius: 14)
                            Text(utilityText("Все панели скрыты", "All panels are hidden"))
                                .font(.system(size: 15, weight: .semibold))
                            Text(utilityText("Верни нужные карточки в настройке панелей.", "Bring back the cards you need in the panel settings."))
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            HStack(spacing: 8) {
                                Button(utilityText("Настроить панели", "Customize panels")) {
                                    showHomeCustomize = true
                                }
                                .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))
                                Button(utilityText("Показать все", "Show all")) {
                                    settings.home.reset()
                                    saveSettings()
                                }
                                .buttonStyle(SoftPillButtonStyle())
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .glassCard(padding: 26)
                    } else {
                        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                            homePanelRow(row, width: contentWidth)
                        }
                    }
                }
                .padding(.horizontal, inset)
                .padding(.top, 28)
                .padding(.bottom, 30)
                .frame(maxWidth: 1120, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    private var visibleHomePanels: [HomePanel] {
        settings.home.visiblePanels.filter { panel in
            switch panel {
            case .stats, .todayPlan, .plannerCard, .studyOverview, .deadlines:
                return settings.isEnabled(.planner)
            case .quote:
                return showDailyQuote
            case .quickNote, .notesCard:
                return settings.isEnabled(.notes)
            case .focusCard:
                return settings.isEnabled(.focus)
            case .materialsCard:
                return settings.isEnabled(.materials)
            }
        }.filter { panel in
            if panel == .deadlines { return !soonDeadlineTasks.isEmpty }
            return true
        }
    }

    private func homePanelRows(_ panels: [HomePanel], width: CGFloat) -> [[HomePanel]] {
        HomePanel.groupedRows(panels).flatMap { row -> [[HomePanel]] in
            guard row.count > 1 else { return [row] }
            let units = row.reduce(0) { $0 + $1.widthWeight }
            let unitWidth = (width - 16 * CGFloat(row.count - 1)) / CGFloat(units)
            if unitWidth >= 210 { return [row] }
            if row.count == 3 && width >= 496 {
                return [Array(row.prefix(2)), Array(row.suffix(1))]
            }
            return row.map { [$0] }
        }
    }

    private func homePanelRow(_ panels: [HomePanel], width: CGFloat) -> some View {
        let spacing: CGFloat = 16
        let totalWeight = max(panels.reduce(0) { $0 + $1.widthWeight }, 1)
        let available = max(width - spacing * CGFloat(max(panels.count - 1, 0)), 220)
        let rowKey = panels.map(\.rawValue).joined(separator: "-")
        let rowHeight = homeRowHeights[rowKey] ?? 0
        func panelWidth(_ panel: HomePanel) -> CGFloat {
            available * CGFloat(panel.widthWeight) / CGFloat(totalWeight)
        }
        return ZStack(alignment: .topLeading) {
            // Invisible measuring pass: natural heights at the final widths.
            HStack(alignment: .top, spacing: spacing) {
                ForEach(panels, id: \.self) { panel in
                    homePanelView(panel)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(width: panelWidth(panel), alignment: .topLeading)
                        .background(
                            GeometryReader { geo in
                                Color.clear.preference(
                                    key: HomeRowHeightKey.self,
                                    value: [rowKey: geo.size.height]
                                )
                            }
                        )
                        .opacity(0)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            // Visible pass: every card in the row shares the tallest natural height.
            HStack(alignment: .top, spacing: spacing) {
                ForEach(panels, id: \.self) { panel in
                    homePanelView(panel)
                        .frame(width: panelWidth(panel), height: rowHeight > 0 ? rowHeight : nil, alignment: .topLeading)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onPreferenceChange(HomeRowHeightKey.self) { values in
            var merged = homeRowHeights
            var changed = false
            for (key, value) in values where value > 0 {
                if abs((merged[key] ?? 0) - value) > 0.5 {
                    merged[key] = value
                    changed = true
                }
            }
            if changed { homeRowHeights = merged }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.86), value: settings.home)
    }

    @ViewBuilder
    private func homePanelView(_ panel: HomePanel) -> some View {
        switch panel {
        case .stats: homeStats
        case .deadlines: deadlineWarningPanel
        case .todayPlan: todayPlanCard
        case .quote: quoteCard
        case .quickNote: quickNoteCard
        case .plannerCard: plannerSummaryCard
        case .focusCard: focusSummaryCard
        case .notesCard: notesSummaryCard
        case .materialsCard: materialsSummaryCard
        case .studyOverview: studyOverviewCard
        }
    }

    private var quoteCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "quote.opening")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(SpogTheme.accent.opacity(0.9))
            Spacer(minLength: 0)
            Text(SpogQuotes.quote(dayIndex: SpogQuotes.todayIndex(date: now), language: language))
                .font(.system(size: 16, weight: .medium, design: .serif))
                .lineSpacing(5)
                .foregroundStyle(.primary.opacity(0.96))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack(spacing: 7) {
                Rectangle()
                    .fill(Color.primary.opacity(0.18))
                    .frame(width: 16, height: 0.75)
                Text(utilityText("Цитата дня", "Daily quote").uppercased())
                    .font(.system(size: 9.5, weight: .semibold))
                    .tracking(1.0)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard(padding: 18)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [SpogTheme.accent.opacity(0.07), .clear],
                        center: .topLeading,
                        startRadius: 4,
                        endRadius: 220
                    )
                )
                .allowsHitTesting(false)
        }
        .transition(.opacity)
    }

    private var quickNoteCard: some View {
        let recent = Array(notes.quickNotes.prefix(3))
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(accentColor)
                Text(utilityText("Быстрая заметка", "Quick note"))
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer(minLength: 4)
                Button {
                    showQuickNoteSheet = true
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(utilityText("Открыть окно быстрой заметки (⇧⌘N)", "Open quick note window (⇧⌘N)"))
                if !notes.quickNotes.isEmpty {
                    Button {
                        noteTagFilter = nil
                        noteSearch = ""
                        selectedSection = .notes
                    } label: {
                        Text(utilityText("Все", "All") + " \(notes.quickNotes.count)")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(accentColor)
                    }
                    .buttonStyle(.plain)
                    .help(utilityText("Открыть заметки", "Open notes"))
                }
            }
            HStack(spacing: 6) {
                TextField(utilityText("Новая заметка…", "New note…"), text: $quickNoteText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6.5)
                    .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .onSubmit { saveQuickNote() }
                Button {
                    saveQuickNote()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(Color(nsColor: .windowBackgroundColor))
                        .frame(width: 28, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.primary.opacity(quickNoteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.28 : 0.92))
                        )
                }
                .buttonStyle(PressScaleButtonStyle())
                .disabled(quickNoteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .help(utilityText("Сохранить", "Save"))
            }
            Spacer(minLength: 0)
            if !recent.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(recent) { note in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(accentColor.opacity(0.6))
                                .frame(width: 4, height: 4)
                            Button {
                                selectedNoteID = note.id
                                loadSelectedNote(note.id)
                                noteSearch = ""
                                noteTagFilter = nil
                                selectedSection = .notes
                            } label: {
                                Text(note.body.replacingOccurrences(of: "\n", with: " "))
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                            .help(utilityText("Открыть заметку", "Open note"))
                            Button {
                                if notes.remove(id: note.id) { saveNotes() }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(.tertiary)
                                    .frame(width: 16, height: 16)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .help(utilityText("Удалить", "Delete"))
                        }
                    }
                }
                .padding(.top, 1)
            }
            if let quickNoteMessage {
                Text(quickNoteMessage)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
        .transition(.opacity)
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.86), value: notes.quickNotes)
    }

    private var studyOverviewCard: some View {
        DisclosureGroup(isExpanded: $showStudyOverview) {
            StudyDashboardCards(planner: planner, schedule: schedule, language: language, now: now,
                                onMarkDone: { id in
                planner.setStatus(taskID: id, status: .done)
                savePlanner()
            })
            .padding(.top, 12)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "chart.bar.doc.horizontal")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(accentColor)
                Text(utilityText("Обзор учёбы", "Study overview"))
                    .font(.system(size: 13, weight: .semibold))
            }
        }
        .tint(.secondary)
        .glassCard(padding: 14)
    }

    private var greetingText: String {
        let hour = Calendar.current.component(.hour, from: now)
        switch hour {
        case 5..<12: return utilityText("Доброе утро", "Good morning")
        case 12..<18: return utilityText("Добрый день", "Good afternoon")
        case 18..<23: return utilityText("Добрый вечер", "Good evening")
        default: return utilityText("Доброй ночи", "Good night")
        }
    }

    private func homeHero(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Label(shortDateLine, systemImage: "calendar")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(accentColor)
                    Text(greetingText)
                        .font(.system(size: width < 550 ? 26 : 34, weight: .semibold, design: .rounded))
                        .tracking(-0.9)
                        .accessibilityAddTraits(.isHeader)
                    Text(nextClassLine ?? strings.homeSubtitle)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if settings.isEnabled(.planner) && !planner.tasks.isEmpty {
                    semesterDial
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { homeQuickActions }
                    .fixedSize(horizontal: true, vertical: false)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)],
                          alignment: .leading, spacing: 8) {
                    homeQuickActions
                }
            }
        }
        .padding(22)
        .environment(\.colorScheme, .dark)
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(LinearGradient(colors: [Color.black, Color(red: 0.095, green: 0.12, blue: 0.17)],
                                     startPoint: .leading, endPoint: .trailing))
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(accentColor.opacity(0.14), lineWidth: 1)
                }
        }
    }

    private var semesterDial: some View {
        Button {
            plannerTab = .tasks
            selectedFilter = .all
            selectedSection = .planner
        } label: {
            ZStack {
                Circle().stroke(accentColor.opacity(0.13), lineWidth: 7)
                Circle()
                    .trim(from: 0, to: CGFloat(min(1, max(0, progress))))
                    .stroke(accentColor, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(Int((progress * 100).rounded()))%")
                    .font(.system(size: 19, weight: .semibold, design: .rounded).monospacedDigit())
            }
            .frame(width: 82, height: 82)
            .padding(6)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(strings.homeStatProgress)
        .accessibilityLabel(Text(strings.homeStatProgress))
        .accessibilityValue(Text("\(doneCount) / \(planner.tasks.count)"))
    }

    @ViewBuilder
    private var homeQuickActions: some View {
        if settings.isEnabled(.planner) {
            Button {
                newTaskFromHome()
            } label: {
                Label(strings.homeQuickTask, systemImage: "plus")
            }
            .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))
        }
        if settings.isEnabled(.notes) {
            Button {
                selectedSection = .notes
                createNote()
            } label: {
                Label(strings.homeQuickNote, systemImage: "square.and.pencil")
            }
            .buttonStyle(SoftPillButtonStyle())
        }
        if settings.isEnabled(.focus) {
            Button {
                selectedSection = .focus
                if !focusSession.isRunning {
                    focusSession.start()
                }
            } label: {
                Label(
                    focusSession.isRunning ? formattedTime(focusSession.remainingSeconds) : strings.homeQuickFocus,
                    systemImage: focusSession.isRunning ? "timer" : "play.fill"
                )
            }
            .buttonStyle(SoftPillButtonStyle())
        }
        Button {
            showHomeCustomize = true
        } label: {
            Label(utilityText("Панели", "Panels"), systemImage: "slider.horizontal.3")
        }
        .buttonStyle(SoftPillButtonStyle())
        .help(utilityText("Порядок и видимость панелей на главной", "Reorder and hide Home panels"))
    }

    private var homeStats: some View {
        let todayCount = planner.tasks(on: now).count
        let weekCount = priorityTasks.count
        let overdue = overdueCount
        return HStack(spacing: 0) {
            StatTile(
                icon: "sun.max.fill",
                tint: accentColor,
                title: strings.homeStatToday,
                value: "\(todayCount)",
                subtitle: strings.homeStatTodaySub,
                action: {
                    plannerTab = .tasks
                    selectedFilter = .next7
                    selectedSection = .planner
                }
            )
            statDivider
            StatTile(
                icon: "exclamationmark.triangle.fill",
                tint: overdue > 0 ? SpogTheme.danger : .secondary,
                title: strings.homeStatOverdue,
                value: "\(overdue)",
                subtitle: overdue > 0 ? strings.homeStatOverdueSub : strings.homeStatOverdueClear,
                action: {
                    plannerTab = .tasks
                    selectedFilter = .all
                    selectedSection = .planner
                }
            )
            statDivider
            StatTile(
                icon: "calendar",
                tint: accentColor,
                title: strings.homeStatWeek,
                value: "\(weekCount)",
                subtitle: strings.homeStatWeekSub,
                action: {
                    plannerTab = .tasks
                    selectedFilter = .next7
                    selectedSection = .planner
                }
            )
            statDivider
            StatTile(
                icon: "chart.line.uptrend.xyaxis",
                tint: SpogTheme.positive,
                title: strings.homeStatProgress,
                value: "\(Int((progress * 100).rounded()))%",
                subtitle: "\(doneCount) / \(planner.tasks.count)",
                progress: progress,
                action: {
                    plannerTab = .tasks
                    selectedFilter = .all
                    selectedSection = .planner
                }
            )
        }
        .glassCard(padding: 4, radius: 16)
    }

    private var statDivider: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.07))
            .frame(width: 1, height: 54)
            .allowsHitTesting(false)
    }

    private var todayEntries: [TodayEntry] {
        var entries: [TodayEntry] = []
        let calendar = Calendar.current
        for task in planner.tasks(on: now) {
            let parts = calendar.dateComponents([.hour, .minute], from: task.dueDate)
            entries.append(
                TodayEntry(
                    id: "task-\(task.id.uuidString)",
                    minutes: (parts.hour ?? 0) * 60 + (parts.minute ?? 0),
                    kind: .task(task)
                )
            )
        }
        for meeting in schedule.meetings(on: now) {
            entries.append(
                TodayEntry(
                    id: "class-\(meeting.id.uuidString)",
                    minutes: meeting.startMinutes,
                    kind: .meeting(meeting)
                )
            )
        }
        return entries.sorted { lhs, rhs in
            if lhs.minutes != rhs.minutes { return lhs.minutes < rhs.minutes }
            return lhs.id < rhs.id
        }
    }

    private func classLiveBadge(for meeting: ClassMeeting) -> (text: String, color: Color)? {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: now)
        let minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        if minutes >= meeting.startMinutes && minutes < meeting.endMinutes {
            return (strings.homeTimelineNow, .primary)
        }
        let until = meeting.startMinutes - minutes
        if until > 0 && until <= 120 {
            return (strings.homeTimelineInMinutes(until), accentColor)
        }
        return nil
    }

    private var todayPlanCard: some View {
        let entries = todayEntries
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "sun.max.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(accentColor)
                VStack(alignment: .leading, spacing: 1) {
                    Text(strings.homeToday)
                        .font(.system(size: 14.5, weight: .semibold))
                    Text(shortDateLine)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(strings.homeViewSchedule) {
                    plannerTab = .schedule
                    selectedSection = .planner
                }
                .buttonStyle(SoftPillButtonStyle())
            }

            if entries.isEmpty {
                HStack(spacing: 12) {
                    IconTile(systemImage: "cup.and.saucer.fill", tint: accentColor, size: 36, cornerRadius: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(strings.homeTimelineFreeTitle)
                            .font(.system(size: 13.5, weight: .semibold))
                        Text(strings.homeTimelineFreeSub)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(10)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.75)
                )
            } else {
                VStack(spacing: 6) {
                    ForEach(entries) { entry in
                        todayEntryRow(entry)
                    }
                }
            }

            Divider()

            HStack(spacing: 8) {
                Text(strings.homeWeek)
                    .font(.system(size: 13.5, weight: .semibold))
                Text("\(priorityTasks.count)")
                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                    .foregroundStyle(accentColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(accentColor.opacity(0.16), in: Capsule())
                Spacer()
                Button {
                    plannerTab = .tasks
                    selectedFilter = .next7
                    selectedSection = .planner
                } label: {
                    Label(strings.homeSeeAll, systemImage: "arrow.right")
                        .labelStyle(.titleAndIcon)
                }
                .buttonStyle(SoftPillButtonStyle())
            }

            if priorityTasks.isEmpty {
                Text(strings.homeNoUpcoming)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            } else {
                VStack(spacing: 2) {
                    ForEach(priorityTasks.prefix(7)) { task in
                        weekTaskRow(task)
                    }
                }
            }
        }
        .glassCard(padding: 14)
        .animation(listAnimation, value: entries.map(\.id))
    }

    @ViewBuilder
    private func todayEntryRow(_ entry: TodayEntry) -> some View {
        switch entry.kind {
        case .task(let task):
            let phrase = duePhrase(for: task.dueDate, now: now, strings: strings)
            let timeText = SpogFormat.hasClockTime(task.dueDate)
                ? SpogFormat.time(SpogFormat.minutes(of: task.dueDate))
                : strings.homeTimelineAllDay
            HStack(spacing: 10) {
                Text(timeText)
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(SpogTheme.danger)
                    .frame(width: 50, alignment: .trailing)
                RoundedRectangle(cornerRadius: 2)
                    .fill(SpogTheme.danger.opacity(0.55))
                    .frame(width: 3, height: 26)
                IconTile(systemImage: task.kind.iconName, tint: task.kind.tint, size: 30, cornerRadius: 9)
                VStack(alignment: .leading, spacing: 1) {
                    Text(task.course)
                        .font(.system(size: 13.5, weight: .semibold))
                        .lineLimit(1)
                    Text(task.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                TagChip(text: phrase.text, color: phrase.color)
                Button {
                    planner.setStatus(taskID: task.id, status: .done)
                    savePlanner()
                } label: {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(strings.focusMarkDone)
            }
            .padding(.vertical, 4)
        case .meeting(let meeting):
            let badge = classLiveBadge(for: meeting)
            HStack(spacing: 10) {
                Text(SpogFormat.time(meeting.startMinutes))
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(accentColor)
                    .frame(width: 50, alignment: .trailing)
                RoundedRectangle(cornerRadius: 2)
                    .fill(accentColor.opacity(0.65))
                    .frame(width: 3, height: 26)
                IconTile(systemImage: "person.2.fill", tint: accentColor, size: 30, cornerRadius: 9)
                VStack(alignment: .leading, spacing: 1) {
                    Text(meeting.course)
                        .font(.system(size: 13.5, weight: .semibold))
                        .lineLimit(1)
                    Text(
                        [meeting.room, meeting.note]
                            .filter { !$0.isEmpty }
                            .joined(separator: " · ")
                            .isEmpty
                            ? strings.modulePlanner
                            : [meeting.room, meeting.note].filter { !$0.isEmpty }.joined(separator: " · ")
                    )
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
                Spacer(minLength: 6)
                if let badge {
                    TagChip(text: badge.text, color: badge.color)
                }
                Text("\(SpogFormat.time(meeting.startMinutes))–\(SpogFormat.time(meeting.endMinutes))")
                    .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
    }

    private func weekTaskRow(_ task: StudyTask) -> some View {
        let phrase = duePhrase(for: task.dueDate, now: now, strings: strings)
        return HStack(spacing: 10) {
            IconTile(systemImage: task.kind.iconName, tint: task.kind.tint, size: 28, cornerRadius: 8)
            VStack(alignment: .leading, spacing: 1) {
                Text(task.course)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                Text(task.title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            TagChip(text: phrase.text, color: phrase.color)
            Text(SpogFormat.dateTime(task.dueDate))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Button {
                planner.setStatus(taskID: task.id, status: .done)
                savePlanner()
            } label: {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help(strings.focusMarkDone)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 4)
    }

    private func moduleCardHeader(_ title: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
            Text(title)
                .font(.system(size: 14.5, weight: .semibold))
            Spacer()
        }
    }

    private var plannerSummaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            moduleCardHeader(strings.modulePlanner, icon: "graduationcap.fill", tint: SpogTheme.accent)
            if priorityTasks.isEmpty {
                Text(strings.homeNoUpcoming)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(priorityTasks.prefix(3)) { task in
                        let phrase = duePhrase(for: task.dueDate, now: now, strings: strings)
                        HStack(spacing: 8) {
                            Image(systemName: task.kind.iconName)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(task.kind.tint)
                                .frame(width: 16)
                            Text("\(task.course) — \(task.title)")
                                .font(.system(size: 12.5, weight: .medium))
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            TagChip(text: phrase.text, color: phrase.color)
                        }
                    }
                }
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.07))
                    Capsule()
                        .fill(accentColor)
                        .frame(width: max(6, geometry.size.width * min(max(progress, 0), 1)))
                }
            }
            .frame(height: 5)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Text("\(doneCount) / \(planner.tasks.count) · \(Int((progress * 100).rounded()))%")
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
                if overdueCount > 0 {
                    Text(strings.homeOverdue(overdueCount))
                        .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(SpogTheme.danger)
                }
                Spacer()
                Button(strings.homeOpenPlanner) {
                    selectedSection = .planner
                }
                .buttonStyle(SoftPillButtonStyle())
            }
        }
        .glassCard(padding: 16)
        .hoverLift()
    }

    private var focusSummaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            moduleCardHeader(strings.moduleFocus, icon: "timer", tint: SpogTheme.accent)
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .stroke(Color.primary.opacity(0.08), lineWidth: 4.5)
                    Circle()
                        .trim(from: 0, to: max(focusSession.progress, 0.03))
                        .stroke(
                            AngularGradient(
                                colors: [SpogTheme.accent, SpogTheme.accentDeep, SpogTheme.accent],
                                center: .center
                            ),
                            style: StrokeStyle(lineWidth: 4.5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .shadow(color: SpogTheme.accent.opacity(0.4), radius: 4)
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(SpogTheme.accent)
                }
                .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 1) {
                    Text(formattedTime(focusSession.remainingSeconds))
                        .font(.system(size: 21, weight: .bold, design: .rounded).monospacedDigit())
                        .tracking(-0.3)
                    Text(focusSession.isRunning ? focusSession.phase.displayTitle(for: language) : strings.homeFocusIdle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 6) {
                Text(strings.homeSessionsDone(completedFocusSessions))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                if focusTodayMinutes > 0 {
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text("\(utilityText("сегодня", "today")) \(focusTodayMinutes) \(utilityText("мин", "min"))")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            HStack {
                Spacer()
                Button(focusSession.isRunning ? strings.focusPause : strings.homeStartFocus) {
                    selectedSection = .focus
                    if focusSession.isRunning {
                        focusSession.pause()
                    } else {
                        focusSession.start()
                    }
                }
                .buttonStyle(SoftPillButtonStyle())
            }
        }
        .glassCard(padding: 16)
        .hoverLift()
    }

    private var notesSummaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            moduleCardHeader(strings.moduleNotes, icon: "note.text", tint: SpogTheme.accent)
            if notes.notes.isEmpty {
                Text(strings.homeNoNotes)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(notes.notes.prefix(3)) { note in
                        HStack(spacing: 8) {
                            Image(systemName: "doc.text")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 16)
                            Text(note.effectiveTitle.isEmpty ? strings.notesUntitled : note.effectiveTitle)
                                .font(.system(size: 12.5, weight: .medium))
                                .lineLimit(1)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            HStack {
                if !notes.notes.isEmpty {
                    Text("\(notes.notes.count)")
                        .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(strings.homeOpenNotes) {
                    selectedSection = .notes
                }
                .buttonStyle(SoftPillButtonStyle())
            }
        }
        .glassCard(padding: 16)
        .hoverLift()
    }

    private var materialsSummaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            moduleCardHeader(strings.moduleMaterials, icon: "folder.fill", tint: SpogTheme.accent)
            Text(strings.homeMaterialsSummary(materials.folders.count))
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.secondary)
            let submissions = materials.folders.filter { $0.category == .submission }.count
            let theory = materials.folders.filter { $0.category == .theory }.count
            if submissions + theory > 0 {
                HStack(spacing: 6) {
                    if submissions > 0 {
                        TagChip(text: "\(MaterialCategory.submission.displayTitle(for: language)): \(submissions)", color: SpogTheme.warning)
                    }
                    if theory > 0 {
                        TagChip(text: "\(MaterialCategory.theory.displayTitle(for: language)): \(theory)", color: accentColor)
                    }
                }
            }
            Spacer(minLength: 0)
            HStack {
                Spacer()
                Button(strings.homeOpenMaterials) {
                    selectedSection = .materials
                }
                .buttonStyle(SoftPillButtonStyle())
            }
        }
        .glassCard(padding: 16)
        .hoverLift()
    }

    // MARK: - Planner

    private var plannerView: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 16) {
                pageHeader(strings.modulePlanner, subtitle: strings.appTagline)
                PillSegmentedControl(
                    options: [
                        PillSegment(value: PlannerTab.tasks, title: strings.plannerTabTasks, icon: "checklist"),
                        PillSegment(value: PlannerTab.schedule, title: strings.plannerTabSchedule, icon: "calendar"),
                    ],
                    selection: $plannerTab,
                    tint: accentColor
                )
                .fixedSize()
            }
            .padding(.horizontal, 28)
            .padding(.top, 40)
            .padding(.bottom, 16)

            Group {
                if plannerTab == .tasks {
                    plannerTasksView
                } else {
                    scheduleView
                }
            }
            .id(plannerTab)
            .transition(reduceMotion ? .identity : .opacity)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: plannerTab)
        }
    }

    private func plannerFilterButton(_ filter: PlannerFilter, title: String, icon: String, count: Int) -> some View {
        let isSelected = selectedFilter == filter
        return Button {
            selectedFilter = filter
        } label: {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .semibold))
                    .frame(width: 18)
                    .foregroundStyle(isSelected ? .white : accentColor)
                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? .white : Color.primary.opacity(0.84))
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text("\(count)")
                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                    .foregroundStyle(isSelected ? .white.opacity(0.9) : .secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(isSelected ? Color.white.opacity(0.22) : Color.primary.opacity(0.07), in: Capsule())
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8.5)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            accentColor
                        )
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var plannerProgressCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(strings.progressTitle)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(Int((progress * 100).rounded()))%")
                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundStyle(accentColor)
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(accentColor)
                        .frame(width: max(6, geometry.size.width * min(max(progress, 0), 1)))
                }
            }
            .frame(height: 6)
            Text("\(doneCount) / \(planner.tasks.count)")
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.05), lineWidth: 1)
        )
    }

    private var plannerTasksView: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text(planner.semesterName.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 4)
                    .lineLimit(1)
                plannerFilterButton(.next7, title: strings.nextSevenDaysHeading, icon: "calendar.badge.clock", count: priorityTasks.count)
                plannerFilterButton(.all, title: strings.allTasksHeading, icon: "tray.full", count: planner.tasks.count)
                Spacer(minLength: 12)
                plannerProgressCard
            }
            .padding(14)
            .frame(width: 224)
            .frame(maxHeight: .infinity, alignment: .topLeading)

            Rectangle()
                .fill(Color.primary.opacity(0.06))
                .frame(width: 1)

            VStack(alignment: .leading, spacing: 0) {
                addTaskForm
                    .padding(.horizontal, 22)
                    .padding(.top, 2)
                    .padding(.bottom, 14)

                if let message = plannerMessage {
                    statusBanner(message, isError: plannerIsError)
                        .padding(.horizontal, 22)
                        .padding(.bottom, 10)
                }

                if !soonDeadlineTasks.isEmpty {
                    deadlineWarningPanel
                        .padding(.horizontal, 22)
                        .padding(.bottom, 12)
                }

                HStack(spacing: 10) {
                    Text(selectedFilter == .all ? strings.allTasksHeading : strings.nextSevenDaysHeading)
                        .font(.system(size: 16, weight: .bold))
                    Text("\(visibleTasks.count)")
                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                        .foregroundStyle(accentColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(accentColor.opacity(0.12), in: Capsule())
                    Spacer()
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                        TextField(strings.plannerSearch, text: $plannerSearch)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5))
                            .frame(width: 170)
                        if !plannerSearch.isEmpty {
                            Button {
                                plannerSearch = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.045), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.primary.opacity(0.05), lineWidth: 1))
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 10)

                if visibleTasks.isEmpty {
                    emptyState(
                        icon: !plannerSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "magnifyingglass" : (selectedFilter == .all ? "tray" : "checklist"),
                        title: !plannerSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? strings.notesNoResults : (selectedFilter == .all ? strings.emptyAllTitle : strings.emptyTitle),
                        subtitle: !plannerSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? strings.plannerSearch : (selectedFilter == .all ? strings.emptyAllSubtitle : strings.emptySubtitle)
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(visibleTasks) { task in
                                TaskRow(
                                    task: task,
                                    language: language,
                                    strings: strings,
                                    canEdit: canSaveToStorage,
                                    accent: accentColor,
                                    now: now,
                                    onStatusChange: { newStatus in
                                        planner.setStatus(taskID: task.id, status: newStatus)
                                        savePlanner()
                                    },
                                    onEdit: { editingTask = task },
                                    onDelete: { taskPendingDeletion = task }
                                )
                            }
                        }
                        .padding(.horizontal, 22)
                        .padding(.top, 2)
                        .padding(.bottom, 26)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .animation(listAnimation, value: selectedFilter)
        .animation(listAnimation, value: visibleTasks.map(\.id))
    }

    // MARK: - Schedule

    private var scheduleView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(strings.scheduleTitle)
                        .font(.system(size: 18, weight: .bold))
                    Text(strings.scheduleSubtitle)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 9) {
                        IconTile(systemImage: editingClass == nil ? "plus" : "pencil", tint: accentColor, size: 26, cornerRadius: 8)
                        Text(editingClass == nil ? strings.scheduleAdd : strings.editButton)
                            .font(.system(size: 14.5, weight: .semibold))
                    }

                    HStack(alignment: .bottom, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(strings.scheduleCourseField)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                            TextField(strings.scheduleCoursePlaceholder, text: $classCourse)
                                .textFieldStyle(.roundedBorder)
                                .frame(minWidth: 140)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(strings.scheduleRoomField)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                            TextField(strings.scheduleRoomPlaceholder, text: $classRoom)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 96)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(strings.scheduleWeekdayField)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Picker(strings.scheduleWeekdayField, selection: $classWeekday) {
                                ForEach(Weekday.mondayFirstOrder, id: \.self) { day in
                                    Text(day.displayTitle(for: language)).tag(day)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 150)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(strings.scheduleStartField)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                            DatePicker(strings.scheduleStartField, selection: $classStartDate, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                                .datePickerStyle(.field)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(strings.scheduleEndField)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                            DatePicker(strings.scheduleEndField, selection: $classEndDate, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                                .datePickerStyle(.field)
                        }
                    }

                    HStack(alignment: .bottom, spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(strings.scheduleNoteField)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                            TextField(strings.scheduleNotePlaceholder, text: $classNote)
                                .textFieldStyle(.roundedBorder)
                                .frame(maxWidth: 320)
                        }
                        Spacer()
                        if editingClass != nil {
                            Button(strings.cancelButton) {
                                resetClassForm()
                            }
                            .buttonStyle(SoftPillButtonStyle())
                        }
                        Button {
                            saveClass()
                        } label: {
                            Label(editingClass == nil ? strings.scheduleAdd : strings.saveButton, systemImage: editingClass == nil ? "plus" : "checkmark")
                        }
                        .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))
                    }
                }
                .glassCard(padding: 16, radius: 16)

                if let message = scheduleMessage {
                    statusBanner(message, isError: scheduleIsError)
                }

                if schedule.meetings.isEmpty {
                    VStack(spacing: 12) {
                        IconTile(systemImage: "calendar", tint: accentColor, size: 48, cornerRadius: 14)
                        Text(strings.scheduleEmptyTitle)
                            .font(.system(size: 15, weight: .semibold))
                        Text(strings.scheduleEmptySubtitle)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .glassCard(padding: 28)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Weekday.mondayFirstOrder, id: \.self) { day in
                            let dayMeetings = schedule.meetings(for: day)
                            if !dayMeetings.isEmpty {
                                scheduleDayCard(day: day, meetings: dayMeetings)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 30)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func scheduleDayCard(day: Weekday, meetings: [ClassMeeting]) -> some View {
        let isToday = day == Weekday.today()
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text(day.displayTitle(for: language))
                    .font(.system(size: 13.5, weight: .bold))
                if isToday {
                    TagChip(text: strings.homeToday, color: accentColor)
                }
                Spacer()
                Text("\(meetings.count)")
                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(Color.primary.opacity(0.06), in: Capsule())
            }
            .padding(.bottom, 6)

            ForEach(Array(meetings.enumerated()), id: \.element.id) { index, meeting in
                if index > 0 {
                    Divider().padding(.vertical, 4)
                }
                scheduleMeetingRow(meeting, isToday: isToday)
            }
        }
        .glassCard(padding: 16, radius: 16)
    }

    private func scheduleMeetingRow(_ meeting: ClassMeeting, isToday: Bool) -> some View {
        let minutes = SpogFormat.minutes(of: now)
        let isLive = isToday && minutes >= meeting.startMinutes && minutes < meeting.endMinutes
        let isNext = isToday && meeting.startMinutes > minutes && meeting.startMinutes - minutes <= 60
        return HStack(spacing: 12) {
            VStack(spacing: 1) {
                Text(SpogFormat.time(meeting.startMinutes))
                    .font(.system(size: 13, weight: .bold).monospacedDigit())
                    .foregroundStyle(isLive ? Color.white : accentColor)
                Text(SpogFormat.time(meeting.endMinutes))
                    .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(isLive ? Color.white.opacity(0.85) : Color.secondary)
            }
            .frame(width: 58)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isLive ? accentColor : accentColor.opacity(0.10))
            )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(meeting.course)
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                    if isLive {
                        TagChip(text: strings.scheduleInProgress, color: SpogTheme.positive)
                    } else if isNext {
                        TagChip(text: strings.homeTimelineInMinutes(meeting.startMinutes - minutes), color: accentColor)
                    }
                }
                if !meeting.room.isEmpty || !meeting.note.isEmpty {
                    HStack(spacing: 6) {
                        if !meeting.room.isEmpty {
                            Label(meeting.room, systemImage: "mappin.and.ellipse")
                        }
                        if !meeting.note.isEmpty {
                            Text(meeting.note)
                        }
                    }
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            HStack(spacing: 2) {
                Button {
                    beginEditingClass(meeting)
                } label: {
                    Image(systemName: "pencil")
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.borderless)
                .help(strings.editButton)
                Button {
                    classPendingDeletion = meeting
                } label: {
                    Image(systemName: "trash")
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.borderless)
                .help(strings.deleteButton)
            }
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 3)
    }

    private func beginEditingClass(_ meeting: ClassMeeting) {
        editingClass = meeting
        classCourse = meeting.course
        classRoom = meeting.room
        classNote = meeting.note
        classWeekday = meeting.weekday
        classStartDate = dateForMinutes(meeting.startMinutes)
        classEndDate = dateForMinutes(meeting.endMinutes)
    }

    private func resetClassForm() {
        editingClass = nil
        classCourse = ""
        classRoom = ""
        classNote = ""
        classStartDate = dateForMinutes(9 * 60)
        classEndDate = dateForMinutes(10 * 60 + 30)
    }

    private func dateForMinutes(_ minutes: Int) -> Date {
        let calendar = Calendar.current
        let hour = min(max(minutes / 60, 0), 23)
        let minute = min(max(minutes % 60, 0), 59)
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
    }

    private func minutesForDate(_ date: Date) -> Int {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }

    private func saveClass() {
        let start = minutesForDate(classStartDate)
        let end = minutesForDate(classEndDate)
        let meeting = ClassMeeting(
            id: editingClass?.id ?? UUID(),
            course: classCourse,
            room: classRoom,
            weekday: classWeekday,
            startMinutes: start,
            endMinutes: end,
            note: classNote
        )
        do {
            if editingClass == nil {
                try schedule.addValidated(meeting)
                scheduleMessage = strings.scheduleAdded(meeting.course)
            } else {
                try schedule.updateValidated(meeting)
                scheduleMessage = strings.scheduleUpdated(meeting.course)
            }
            scheduleIsError = false
            saveSchedule()
            resetClassForm()
        } catch ScheduleError.emptyCourse {
            scheduleIsError = true
            scheduleMessage = strings.scheduleEmptyCourseError
        } catch ScheduleError.invalidTime {
            scheduleIsError = true
            scheduleMessage = strings.scheduleInvalidTimeError
        } catch ScheduleError.duplicate {
            scheduleIsError = true
            scheduleMessage = strings.scheduleDuplicateError
        } catch ScheduleError.notFound {
            scheduleIsError = true
            scheduleMessage = strings.scheduleNotFoundError
        } catch {
            scheduleIsError = true
            scheduleMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func deleteClass(_ meeting: ClassMeeting) {
        guard schedule.remove(id: meeting.id) else {
            scheduleIsError = true
            scheduleMessage = strings.scheduleNotFoundError
            return
        }
        if editingClass?.id == meeting.id {
            resetClassForm()
        }
        scheduleIsError = false
        scheduleMessage = strings.scheduleDeleted(meeting.course)
        saveSchedule()
    }

    private func saveSchedule() {
        do {
            try ScheduleStore.save(schedule, to: scheduleURL)
        } catch {
            scheduleIsError = true
            scheduleMessage = strings.genericError(error.localizedDescription)
        }
    }

    private var showAllTasks: Bool {
        selectedFilter == .all
    }

    private var visibleTasks: [StudyTask] {
        let base = showAllTasks ? planner.tasks.sorted { $0.dueDate < $1.dueDate } : priorityTasks
        let needle = plannerSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return base }
        return base.filter {
            $0.course.localizedCaseInsensitiveContains(needle) ||
            $0.title.localizedCaseInsensitiveContains(needle) ||
            $0.kind.displayTitle(for: language).localizedCaseInsensitiveContains(needle)
        }
    }

    private var addTaskForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                IconTile(systemImage: "plus", tint: accentColor, size: 26, cornerRadius: 8)
                Text(strings.addSectionTitle)
                    .font(.system(size: 14.5, weight: .semibold))
            }

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .bottom, spacing: 12) {
                    addTaskCourseField
                    addTaskTitleField
                }
                VStack(alignment: .leading, spacing: 10) {
                    addTaskCourseField
                    addTaskTitleField
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .bottom, spacing: 14) {
                    addTaskTypePicker
                    addTaskDueField
                    Spacer(minLength: 0)
                    addTaskButton
                }
                VStack(alignment: .leading, spacing: 12) {
                    addTaskTypePicker
                    HStack(alignment: .bottom, spacing: 12) {
                        addTaskDueField
                        Spacer(minLength: 0)
                        addTaskButton
                    }
                }
            }
        }
        .glassCard(padding: 16, radius: 16)
    }

    private var addTaskCourseField: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(strings.courseField)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            TextField(strings.coursePlaceholder, text: $course)
                .textFieldStyle(.roundedBorder)
                .onSubmit { addTask() }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var addTaskTitleField: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(strings.taskField)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            TextField(strings.taskPlaceholder, text: $title)
                .textFieldStyle(.roundedBorder)
                .onSubmit { addTask() }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var addTaskTypePicker: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(strings.typePicker)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            PillSegmentedControl(
                options: AssessmentKind.allCases.map { item in
                    PillSegment(value: item, title: item.displayTitle(for: language))
                },
                selection: $kind,
                tint: accentColor
            )
        }
    }

    private var addTaskDueField: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(strings.dueLabel)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            DatePicker(strings.dueLabel, selection: $dueDate, displayedComponents: [.date, .hourAndMinute])
                .labelsHidden()
                .datePickerStyle(.field)
                .fixedSize()
        }
    }

    private var addTaskButton: some View {
        Button(action: addTask) {
            Label(strings.addButton, systemImage: "plus")
                .lineLimit(1)
        }
        .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))
        .disabled(!canSaveToStorage)
        .fixedSize()
    }

    private func emptyState(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.headline)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 340)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 40)
    }

    private func statusBanner(_ message: String, isError: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
            Text(message)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .font(.callout)
        .foregroundStyle(isError ? SpogTheme.danger : Color.secondary)
    }

    // MARK: - Focus

    private var focusView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 16) {
                    pageHeader(strings.focusTitle, subtitle: strings.focusSubtitle)
                    PillSegmentedControl(
                        options: [
                            PillSegment(value: FocusTab.focus, title: strings.focusTabFocus, icon: "timer"),
                            PillSegment(value: FocusTab.timer, title: strings.focusTabTimer, icon: "hourglass"),
                            PillSegment(value: FocusTab.eyeRest, title: strings.focusTabEyeRest, icon: "eye.fill"),
                        ],
                        selection: $focusTab,
                        tint: accentColor
                    )
                    .fixedSize()
                }

                Group {
                    switch focusTab {
                    case .focus:
                        focusTimerPane
                    case .timer:
                        countdownPane
                    case .eyeRest:
                        eyeRestPane
                    }
                }
                .id(focusTab)
                .transition(reduceMotion ? .identity : .opacity)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: focusTab)
            }
            .padding(.horizontal, 28)
            .padding(.top, 40)
            .padding(.bottom, 30)
            .frame(maxWidth: 1040, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var focusTimerPane: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let message = focusMessage {
                statusBanner(message, isError: false)
                    .glassCard(padding: 10, radius: 12)
            }

            HStack(alignment: .top, spacing: 18) {
                VStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .stroke(Color.primary.opacity(0.07), lineWidth: 10)
                        Circle()
                            .trim(from: 0, to: max(focusSession.progress, 0.004))
                            .stroke(
                                Color.primary.opacity(0.88),
                                style: StrokeStyle(lineWidth: 10, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .animation(reduceMotion ? nil : .linear(duration: 0.25), value: focusSession.progress)
                        VStack(spacing: 5) {
                            Text(focusSession.phase.displayTitle(for: language).uppercased())
                                .font(.system(size: 10, weight: .semibold))
                                .tracking(1.0)
                                .foregroundStyle(.secondary)
                            Text(formattedTime(focusSession.remainingSeconds))
                                .font(.system(size: 44, weight: .semibold).monospacedDigit())
                                .foregroundStyle(.primary)
                                .contentTransition(.opacity)
                            Text(strings.focusCycle(focusSession.cycleNumber, of: focusSession.settings.cyclesBeforeLongBreak))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 228, height: 228)
                    .animation(.easeInOut(duration: 0.3), value: focusSession.isRunning)

                    HStack(spacing: 8) {
                        Button {
                            if focusSession.isRunning {
                                focusSession.pause()
                            } else {
                                focusSession.start()
                            }
                        } label: {
                            Label(
                                focusSession.isRunning ? strings.focusPause : (focusSession.remainingSeconds < focusSession.totalSeconds ? strings.focusResume : strings.focusStart),
                                systemImage: focusSession.isRunning ? "pause.fill" : "play.fill"
                            )
                            .frame(minWidth: 92)
                        }
                        .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))

                        Button {
                            focusSession.reset()
                        } label: {
                            Label(strings.focusReset, systemImage: "arrow.counterclockwise")
                                .labelStyle(.iconOnly)
                        }
                        .buttonStyle(SoftPillButtonStyle())
                        .help(strings.focusReset)

                        Button {
                            focusSession.skip()
                        } label: {
                            Label(strings.focusSkip, systemImage: "forward.end.fill")
                                .labelStyle(.iconOnly)
                        }
                        .buttonStyle(SoftPillButtonStyle())
                        .help(strings.focusSkip)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
                .glassCard(padding: 20, radius: 20)

                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 7) {
                            Image(systemName: "target")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(accentColor)
                            Text(strings.focusFocusOn.uppercased())
                                .font(.system(size: 10, weight: .bold))
                                .tracking(0.8)
                                .foregroundStyle(.secondary)
                        }
                        if activeFocusTasks.isEmpty {
                            Text(strings.focusNoTask)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.secondary)
                        } else {
                            Picker("", selection: $focusTaskID) {
                                Text(strings.focusNoTask).tag(UUID?.none)
                                ForEach(activeFocusTasks) { task in
                                    Text("\(task.course) — \(task.title)").tag(UUID?.some(task.id))
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if let task = selectedFocusTask {
                            HStack(spacing: 8) {
                                TagChip(text: task.kind.displayTitle(for: language), color: task.kind.tint)
                                TagChip(
                                    text: duePhrase(for: task.dueDate, now: now, strings: strings).text,
                                    color: duePhrase(for: task.dueDate, now: now, strings: strings).color
                                )
                                Spacer(minLength: 0)
                                Button(strings.focusMarkDone) {
                                    planner.setStatus(taskID: task.id, status: .done)
                                    savePlanner()
                                    focusTaskID = nil
                                    focusMessage = strings.focusTaskDone
                                }
                                .buttonStyle(SoftPillButtonStyle())
                            }
                        }
                    }

                    Divider()

                    focusHistoryStats

                    Divider()

                    Text(strings.focusTitle)
                        .font(.system(size: 14, weight: .semibold))

                    focusSettingRow(strings.focusWorkMinutes, value: Binding(
                        get: { settings.focus.workMinutes },
                        set: { settings.focus.workMinutes = min(max($0, 1), 180); applyFocusSettings() }
                    ), range: 1...180)

                    focusSettingRow(strings.focusBreakMinutes, value: Binding(
                        get: { settings.focus.breakMinutes },
                        set: { settings.focus.breakMinutes = min(max($0, 1), 60); applyFocusSettings() }
                    ), range: 1...60)

                    focusSettingRow(strings.focusLongBreakMinutes, value: Binding(
                        get: { settings.focus.longBreakMinutes },
                        set: { settings.focus.longBreakMinutes = min(max($0, 1), 120); applyFocusSettings() }
                    ), range: 1...120)

                    focusSettingRow(strings.focusCycles, value: Binding(
                        get: { settings.focus.cyclesBeforeLongBreak },
                        set: { settings.focus.cyclesBeforeLongBreak = min(max($0, 2), 8); applyFocusSettings() }
                    ), range: 2...8)

                    Text(strings.focusHint)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: 400, alignment: .leading)
                .glassCard(padding: 18, radius: 20)
            }
        }
    }

    private var countdownPane: some View {
        let isFinished = countdown.hasFinished
        return HStack(alignment: .top, spacing: 18) {
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(Color.primary.opacity(0.07), lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: max(countdown.progress, 0.004))
                        .stroke(
                            Color.primary.opacity(0.88),
                            style: StrokeStyle(lineWidth: 10, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(reduceMotion ? nil : .linear(duration: 0.25), value: countdown.progress)
                    VStack(spacing: 5) {
                        Text(isFinished ? strings.timerFinished.uppercased() : strings.timerLabel.uppercased())
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(1.0)
                            .foregroundStyle(.secondary)
                        Text(formattedTime(countdown.remainingSeconds))
                            .font(.system(size: 44, weight: .semibold).monospacedDigit())
                            .foregroundStyle(.primary)
                        Text("\(countdown.totalMinutes) min")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 228, height: 228)

                HStack(spacing: 8) {
                    Button {
                        countdownMessage = nil
                        if countdown.isRunning {
                            countdown.pause()
                        } else {
                            countdown.start()
                        }
                    } label: {
                        Label(
                            countdown.isRunning ? strings.focusPause : (countdown.remainingSeconds < countdown.totalSeconds && !isFinished ? strings.focusResume : strings.focusStart),
                            systemImage: countdown.isRunning ? "pause.fill" : "play.fill"
                        )
                        .frame(minWidth: 92)
                    }
                    .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))

                    Button {
                        countdown.reset()
                        countdownMessage = nil
                    } label: {
                        Label(strings.focusReset, systemImage: "arrow.counterclockwise")
                            .labelStyle(.iconOnly)
                    }
                    .buttonStyle(SoftPillButtonStyle())
                    .help(strings.focusReset)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 22)
            .glassCard(padding: 20, radius: 20)

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 9) {
                    IconTile(systemImage: "hourglass", tint: accentColor, size: 30, cornerRadius: 9)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(strings.focusTabTimer)
                            .font(.system(size: 15, weight: .semibold))
                        Text(strings.timerSubtitle)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                if let message = countdownMessage {
                    statusBanner(message, isError: false)
                }

                Text(strings.timerDuration.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach([1, 5, 10, 15, 25, 45, 60], id: \.self) { minutes in
                        countdownPresetButton(minutes)
                    }
                }

                focusSettingRow(strings.timerDuration, value: Binding(
                    get: { countdownMinutes },
                    set: { setCountdownMinutes($0) }
                ), range: 1...180)

                Divider()

                HStack(spacing: 8) {
                    Button {
                        setCountdownMinutes(max(countdownMinutes - 1, 1))
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 11, weight: .bold))
                            .frame(width: 14, height: 14)
                    }
                    .buttonStyle(SoftPillButtonStyle())
                    .disabled(countdownMinutes <= 1)

                    Text("\(countdownMinutes) min")
                        .font(.system(size: 15, weight: .bold).monospacedDigit())
                        .frame(minWidth: 68)

                    Button {
                        setCountdownMinutes(min(countdownMinutes + 1, 180))
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .bold))
                            .frame(width: 14, height: 14)
                    }
                    .buttonStyle(SoftPillButtonStyle())
                    .disabled(countdownMinutes >= 180)

                    Spacer()
                }

                Text(strings.timerHint)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: 400, alignment: .leading)
            .glassCard(padding: 18, radius: 20)
        }
    }

    private func countdownPresetButton(_ minutes: Int) -> some View {
        let isSelected = countdownMinutes == minutes
        return Button {
            setCountdownMinutes(minutes)
        } label: {
            Text("\(minutes)")
                .font(.system(size: 13, weight: .bold).monospacedDigit())
                .foregroundStyle(isSelected ? Color.white : Color.primary.opacity(0.8))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background {
                    if isSelected {
                        Capsule().fill(
                            accentColor
                        )
                    } else {
                        Capsule().fill(Color.primary.opacity(0.06))
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("\(minutes) min")
    }

    private var eyeRestPane: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !settings.breakReminder.isEnabled {
                HStack(alignment: .center, spacing: 16) {
                    IconTile(systemImage: "eye.fill", tint: accentColor, size: 50, cornerRadius: 15)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(strings.eyeRestTitle)
                            .font(.system(size: 16, weight: .bold))
                        Text(strings.eyeRestSubtitle)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Button(strings.eyeRestEnable) {
                        var updated = settings.breakReminder
                        updated.isEnabled = true
                        updateBreakReminder(updated)
                    }
                    .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))
                }
                .glassCard(padding: 20, radius: 20)

                Text(strings.eyeRestDisclaimer)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 4)
            } else {
                HStack(alignment: .top, spacing: 18) {
                    eyeRestStatusCard
                        .frame(maxWidth: .infinity)
                    eyeRestSettingsCard
                        .frame(maxWidth: 400, alignment: .leading)
                }
            }
            warmUpCard
            EyeExerciseGuideCard(language: language, onStart: { showEyeGuide = true })
                .glassCard(padding: 18, radius: 20)
        }
    }

    private var warmUpCard: some View {
        let isDue = warmUpReminder.isDue && settings.warmUp.isEnabled
        let isQuiet = breakReminder.isInQuietHours(at: now)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                IconTile(systemImage: "figure.cooldown", tint: accentColor, size: 32, cornerRadius: 9)
                VStack(alignment: .leading, spacing: 1) {
                    Text(utilityText("Разминка в случайный момент", "Random-time warm-up"))
                        .font(.system(size: 14, weight: .bold))
                    Text(utilityText("Напомним сделать короткую разминку и зарядку для глаз через случайный промежуток.",
                                     "Reminds you to do a short warm-up and eye exercises after a random interval."))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Toggle("", isOn: Binding(
                    get: { settings.warmUp.isEnabled },
                    set: { enabled in
                        var updated = settings.warmUp
                        updated.isEnabled = enabled
                        updateWarmUp(updated)
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }

            if settings.warmUp.isEnabled {
                Divider()
                HStack(alignment: .center, spacing: 18) {
                    ZStack {
                        Circle()
                            .stroke(Color.primary.opacity(0.07), lineWidth: 8)
                        if isDue {
                            Circle()
                                .fill(Color.primary.opacity(0.08))
                            Image(systemName: "figure.cooldown")
                                .font(.system(size: 22, weight: .medium))
                                .foregroundStyle(.primary)
                        } else {
                            Circle()
                                .trim(from: 0, to: max(warmUpReminder.progress, 0.006))
                                .stroke(
                                    Color.primary.opacity(0.88),
                                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .animation(reduceMotion ? nil : .linear(duration: 0.25), value: warmUpReminder.progress)
                            VStack(spacing: 2) {
                                Text(formattedTime(warmUpReminder.remainingSeconds))
                                    .font(.system(size: 19, weight: .semibold).monospacedDigit())
                                Text(utilityText("до разминки", "until warm-up"))
                                    .font(.system(size: 8.5, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(width: 108, height: 108)

                    VStack(alignment: .leading, spacing: 10) {
                        if isDue {
                            Text(utilityText("Пора размяться!", "Time to warm up!"))
                                .font(.system(size: 15, weight: .bold))
                            Text(utilityText("Сделай короткую зарядку для глаз и тела — встроенный тренажёр проведёт по шагам.",
                                             "Do a short eye and body routine — the built-in trainer walks you through the steps."))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                            HStack(spacing: 8) {
                                Button(utilityText("Начать разминку", "Start warm-up")) {
                                    showEyeGuide = true
                                }
                                .buttonStyle(PrimaryPillButtonStyle(tint: SpogTheme.accent))
                                Button(utilityText("Отложить", "Snooze")) {
                                    warmUpReminder.snooze()
                                }
                                .buttonStyle(SoftPillButtonStyle())
                                Button(utilityText("Готово", "Done")) {
                                    warmUpReminder.dismiss()
                                }
                                .buttonStyle(SoftPillButtonStyle())
                            }
                        } else {
                            Text(isQuiet ? utilityText("Тихие часы — напоминания на паузе", "Quiet hours — reminders are paused")
                                         : utilityText("Следующая разминка через случайный интервал", "Next warm-up after a random interval"))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(isQuiet ? .secondary : .primary)
                            HStack(spacing: 8) {
                                Button {
                                    showEyeGuide = true
                                } label: {
                                    Label(utilityText("Тренажёр", "Trainer"), systemImage: "play.fill")
                                }
                                .buttonStyle(PrimaryPillButtonStyle(tint: SpogTheme.accent))
                                Button(utilityText("Перенести", "Reschedule")) {
                                    warmUpReminder.reset()
                                }
                                .buttonStyle(SoftPillButtonStyle())
                            }
                        }
                        HStack(spacing: 14) {
                            Stepper(value: Binding(
                                get: { settings.warmUp.minMinutes },
                                set: { value in
                                    var updated = settings.warmUp
                                    updated.minMinutes = value
                                    if updated.maxMinutes < value { updated.maxMinutes = value }
                                    updateWarmUp(updated)
                                }
                            ), in: 5...240, step: 5) {
                                Text(utilityText("от", "from") + " \(settings.warmUp.minMinutes) \(utilityText("мин", "min"))")
                                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                            }
                            .fixedSize()
                            Stepper(value: Binding(
                                get: { settings.warmUp.maxMinutes },
                                set: { value in
                                    var updated = settings.warmUp
                                    updated.maxMinutes = value
                                    if updated.minMinutes > value { updated.minMinutes = value }
                                    updateWarmUp(updated)
                                }
                            ), in: 5...240, step: 5) {
                                Text(utilityText("до", "to") + " \(settings.warmUp.maxMinutes) \(utilityText("мин", "min"))")
                                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                            }
                            .fixedSize()
                            Stepper(value: Binding(
                                get: { settings.warmUp.snoozeMinutes },
                                set: { value in
                                    var updated = settings.warmUp
                                    updated.snoozeMinutes = value
                                    updateWarmUp(updated)
                                }
                            ), in: 1...60) {
                                Text(utilityText("отложить", "snooze") + " \(settings.warmUp.snoozeMinutes) \(utilityText("мин", "min"))")
                                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                            }
                            .fixedSize()
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .glassCard(padding: 18, radius: 20)
    }

    private var eyeRestStatusCard: some View {
        let inQuiet = breakReminder.isInQuietHours(at: now)
        let isDue = breakReminder.isDue
        let ringColor: Color = Color.primary
        let statusTitle: String = {
            if isDue { return strings.eyeRestDueTitle }
            if breakReminder.isPaused { return strings.eyeRestPaused }
            if inQuiet { return strings.eyeRestQuietActive }
            return strings.eyeRestNext
        }()
        return VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.07), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: max(breakReminder.progress, 0.004))
                    .stroke(
                        ringColor.opacity(0.88),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .linear(duration: 0.25), value: breakReminder.progress)
                VStack(spacing: 6) {
                    Image(systemName: isDue ? "eye.fill" : "eye")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(ringColor)
                    Text(isDue ? formattedTime(0) : formattedTime(breakReminder.remainingSeconds))
                        .font(.system(size: isDue ? 40 : 42, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.primary)
                }
            }
            .frame(width: 220, height: 220)

            Text(statusTitle)
                .font(.system(size: 14, weight: .bold))
                .multilineTextAlignment(.center)

            if isDue {
                Text(strings.eyeRestDueSubtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                HStack(spacing: 8) {
                    Button(strings.eyeRestSnoozeButton) {
                        breakReminder.snooze()
                    }
                    .buttonStyle(SoftPillButtonStyle())
                    Button(strings.eyeRestDone) {
                        breakReminder.dismiss()
                    }
                    .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))
                }
            } else {
                HStack(spacing: 8) {
                    Button {
                        if breakReminder.isPaused {
                            breakReminder.resume()
                        } else {
                            breakReminder.pause()
                        }
                    } label: {
                        Label(
                            breakReminder.isPaused ? strings.focusResume : strings.focusPause,
                            systemImage: breakReminder.isPaused ? "play.fill" : "pause.fill"
                        )
                        .frame(minWidth: 82)
                    }
                    .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))

                    Button(strings.eyeRestSnoozeButton) {
                        breakReminder.snooze()
                    }
                    .buttonStyle(SoftPillButtonStyle())
                }
            }
        }
        .padding(.vertical, 22)
        .glassCard(padding: 20, radius: 20)
    }

    private var eyeRestSettingsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle(isOn: Binding(
                get: { settings.breakReminder.isEnabled },
                set: { enabled in
                    var updated = settings.breakReminder
                    updated.isEnabled = enabled
                    updateBreakReminder(updated)
                }
            )) {
                HStack(spacing: 9) {
                    IconTile(systemImage: "eye.fill", tint: accentColor, size: 30, cornerRadius: 9)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(strings.eyeRestTitle)
                            .font(.system(size: 14, weight: .semibold))
                        Text(strings.eyeRestSubtitle)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .toggleStyle(.switch)

            Divider()

            focusSettingRow(strings.eyeRestInterval, value: Binding(
                get: { settings.breakReminder.intervalMinutes },
                set: { minutes in
                    var updated = settings.breakReminder
                    updated.intervalMinutes = minutes
                    updateBreakReminder(updated)
                }
            ), range: 1...180)

            focusSettingRow(strings.eyeRestSnooze, value: Binding(
                get: { settings.breakReminder.snoozeMinutes },
                set: { minutes in
                    var updated = settings.breakReminder
                    updated.snoozeMinutes = minutes
                    updateBreakReminder(updated)
                }
            ), range: 1...60)

            Divider()

            Toggle(strings.eyeRestQuiet, isOn: Binding(
                get: { settings.breakReminder.quietHoursEnabled },
                set: { enabled in
                    var updated = settings.breakReminder
                    updated.quietHoursEnabled = enabled
                    updateBreakReminder(updated)
                }
            ))
            .toggleStyle(.switch)

            if settings.breakReminder.quietHoursEnabled {
                HStack(spacing: 12) {
                    HStack(spacing: 6) {
                        Text(strings.eyeRestQuietFrom)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                        Picker(strings.eyeRestQuietFrom, selection: Binding(
                            get: { settings.breakReminder.quietStartHour },
                            set: { hour in
                                var updated = settings.breakReminder
                                updated.quietStartHour = hour
                                updateBreakReminder(updated)
                            }
                        )) {
                            ForEach(0..<24, id: \.self) { hour in
                                Text(String(format: "%02d:00", hour)).tag(hour)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .frame(width: 88)
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 6) {
                        Text(strings.eyeRestQuietTo)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                        Picker(strings.eyeRestQuietTo, selection: Binding(
                            get: { settings.breakReminder.quietEndHour },
                            set: { hour in
                                var updated = settings.breakReminder
                                updated.quietEndHour = hour
                                updateBreakReminder(updated)
                            }
                        )) {
                            ForEach(0..<24, id: \.self) { hour in
                                Text(String(format: "%02d:00", hour)).tag(hour)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .frame(width: 88)
                    }
                }
            }

            Text(strings.eyeRestDisclaimer)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.tertiary)
        }
        .glassCard(padding: 18, radius: 20)
    }

    private func focusSettingRow(_ title: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
            Spacer()
            Stepper(value: value, in: range) {
                Text("\(value.wrappedValue)")
                    .font(.subheadline.monospacedDigit())
                    .frame(minWidth: 28, alignment: .trailing)
            }
            .fixedSize()
        }
    }

    private func formattedTime(_ seconds: Int) -> String {
        let clamped = max(seconds, 0)
        return String(format: "%02d:%02d", clamped / 60, clamped % 60)
    }

    private func tickFocusTimer() {
        let wasRunning = focusSession.isRunning
        let previousCompleted = focusSession.completedWorkCycles
        guard focusSession.tick() else { return }
        if focusSession.completedWorkCycles > previousCompleted {
            completedFocusSessions += 1
            UserDefaults.standard.set(completedFocusSessions, forKey: "spog.completedFocusSessions")
            let task = selectedFocusTask
            var updated = focusHistory
            updated.add(
                FocusRecord(
                    completedAt: now,
                    minutes: focusSession.settings.workMinutes,
                    taskTitle: task?.title,
                    course: task?.course
                )
            )
            focusHistory = updated
            saveFocusHistory()
        }
        _ = wasRunning
        NSSound.beep()
    }

    private func saveFocusHistory() {
        do {
            try FocusHistoryStore.save(focusHistory, to: focusHistoryURL)
        } catch {
            focusMessage = strings.genericError(error.localizedDescription)
        }
    }

    private var focusTodayMinutes: Int {
        focusHistory.minutes(on: now)
    }

    private var focusTodaySessions: Int {
        focusHistory.sessions(on: now)
    }

    private var focusWeekMinutes: Int {
        focusHistory.minutesInLastWeek(asOf: now)
    }

    private var focusStreak: Int {
        focusHistory.currentStreak(asOf: now)
    }

    private var focusHistoryStats: some View {
        let days = focusHistory.lastDays(7, endingAt: now)
        let peak = max(days.map(\.minutes).max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SpogTheme.positive)
                Text(strings.focusCompleted(completedFocusSessions))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                if focusStreak > 0 {
                    TagChip(
                        text: "\(focusStreak) \(utilityText("дн. подряд", "day streak"))",
                        systemImage: "flame.fill",
                        color: accentColor
                    )
                }
            }
            HStack(spacing: 6) {
                historyMetric(
                    title: utilityText("Сегодня", "Today"),
                    value: "\(focusTodayMinutes) \(utilityText("мин", "min"))",
                    detail: "\(focusTodaySessions) \(utilityText("сессий", "sessions"))"
                )
                historyMetric(
                    title: utilityText("За 7 дней", "Last 7 days"),
                    value: "\(focusWeekMinutes) \(utilityText("мин", "min"))",
                    detail: "\(focusHistory.records.filter { $0.completedAt >= now.addingTimeInterval(-7 * 86_400) }.count) \(utilityText("сессий", "sessions"))"
                )
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(utilityText("Последние 7 дней", "Last 7 days"))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                        VStack(spacing: 4) {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(
                                    day.minutes > 0
                                        ? (index == days.count - 1 ? accentColor : accentColor.opacity(0.42))
                                        : Color.primary.opacity(0.08)
                                )
                                .frame(height: max(CGFloat(day.minutes) / CGFloat(peak) * 38, 3))
                            Text(day.date.formatted(.dateTime.weekday(.narrow)))
                                .font(.system(size: 9, weight: index == days.count - 1 ? .bold : .medium))
                                .foregroundStyle(index == days.count - 1 ? accentColor : Color.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 58, alignment: .bottom)
                        .help("\(day.date.formatted(date: .abbreviated, time: .omitted)): \(day.minutes) \(utilityText("мин", "min"))")
                        .accessibilityLabel("\(day.date.formatted(date: .abbreviated, time: .omitted)): \(day.minutes) \(utilityText("мин", "min"))")
                    }
                }
                .frame(height: 58)
                .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.82), value: focusHistory)
                if focusHistory.records.isEmpty {
                    Text(utilityText("Заверши первую сессию — здесь появится график.", "Finish your first session to see the chart."))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.top, 1)
        }
    }

    private func historyMetric(title: String, value: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(.tertiary)
            Text(value)
                .font(.system(size: 14, weight: .bold).monospacedDigit())
            Text(detail)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func applyFocusSettings() {
        settings.focus = settings.focus.clamped()
        saveSettings()
        if !focusSession.isRunning {
            focusSession = FocusSession(settings: settings.focus)
        }
    }

    private func setCountdownMinutes(_ minutes: Int) {
        let clamped = min(max(minutes, 1), 180)
        countdownMinutes = clamped
        countdown.setDuration(minutes: clamped)
        countdownMessage = nil
        UserDefaults.standard.set(clamped, forKey: "spog.countdownMinutes")
    }

    private func updateBreakReminder(_ newSettings: BreakReminderSettings) {
        let clamped = newSettings.clamped()
        settings.breakReminder = clamped
        breakReminder.apply(settings: clamped)
        saveSettings()
    }

    private func updateWarmUp(_ newSettings: WarmUpSettings) {
        let clamped = newSettings.clamped()
        settings.warmUp = clamped
        warmUpReminder.apply(settings: clamped)
        saveSettings()
    }

    private func tickTimers() {
        guard settings.isEnabled(.focus) else { return }
        if countdown.isRunning {
            if countdown.tick() {
                countdownMessage = strings.timerFinishedHint
                playGentleChime()
            }
        }
        if settings.breakReminder.isEnabled && breakReminder.tick(at: now) {
            playGentleChime()
        }
        if settings.warmUp.isEnabled && warmUpReminder.tick(at: now, isQuiet: breakReminder.isInQuietHours(at: now)) {
            playGentleChime()
        }
    }

    private func utilityText(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    private func saveQuickNote() {
        let body = quickNoteText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return }
        if let error = addQuickNote(body) {
            quickNoteMessage = error
        } else {
            quickNoteText = ""
            quickNoteMessage = utilityText("Заметка сохранена.", "Note saved.")
        }
    }

    private func playGentleChime() {
        if let sound = NSSound(named: NSSound.Name("Glass")) {
            _ = sound.play()
        } else {
            NSSound.beep()
        }
    }

    // MARK: - Notes

    private var filteredNotes: [Note] {
        notes.filtered(query: noteSearch, tag: noteTagFilter)
    }

    private var notesView: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    IconTile(systemImage: "note.text", tint: accentColor, size: 30, cornerRadius: 9)
                    Text(strings.moduleNotes)
                        .font(.system(size: 17, weight: .bold))
                    Spacer()
                    Button {
                        createNote()
                    } label: {
                        Label(strings.notesNew, systemImage: "plus")
                            .labelStyle(.iconOnly)
                    }
                    .buttonStyle(SoftPillButtonStyle())
                    .help(strings.notesNew)
                }
                .padding(.horizontal, 14)
                .padding(.top, 46)
                .padding(.bottom, 12)

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    TextField(strings.notesSearch, text: $noteSearch)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.05), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.05), lineWidth: 1))
                .padding(.horizontal, 12)
                .padding(.bottom, notes.allTags.isEmpty ? 8 : 6)

                if !notes.allTags.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            noteFilterChip(
                                title: utilityText("Все", "All"),
                                selected: noteTagFilter == nil
                            ) {
                                noteTagFilter = nil
                            }
                            ForEach(notes.allTags, id: \.self) { tag in
                                noteFilterChip(
                                    title: "#\(tag)",
                                    selected: noteTagFilter?.caseInsensitiveCompare(tag) == .orderedSame
                                ) {
                                    noteTagFilter = noteTagFilter?.caseInsensitiveCompare(tag) == .orderedSame ? nil : tag
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                    }
                    .padding(.bottom, 8)
                }

                if notes.notes.isEmpty {
                    VStack(spacing: 10) {
                        IconTile(systemImage: "note.text", tint: accentColor, size: 44, cornerRadius: 13)
                        Text(strings.notesEmptyTitle)
                            .font(.system(size: 14, weight: .semibold))
                        Text(strings.notesEmptySubtitle)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if filteredNotes.isEmpty {
                    Text(strings.notesNoResults)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(filteredNotes) { note in
                                noteListRow(note)
                                    .transition(.opacity.combined(with: .move(edge: .leading)))
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.bottom, 12)
                        .animation(listAnimation, value: filteredNotes.map(\.id))
                    }
                    .animation(listAnimation, value: noteTagFilter)
                }
            }
            .frame(width: 250)
            .animation(listAnimation, value: notes.notes.map(\.id))
            .background {
                VisualEffectBackground(material: .sidebar, blendingMode: .behindWindow)
            }

            Rectangle()
                .fill(Color.primary.opacity(0.06))
                .frame(width: 1)

            VStack(alignment: .leading, spacing: 0) {
                if let noteID = selectedNoteID, notes.notes.contains(where: { $0.id == noteID }) {
                    HStack(spacing: 10) {
                        TextField(strings.notesTitlePlaceholder, text: $noteTitle)
                            .textFieldStyle(.plain)
                            .font(.system(size: 22, weight: .bold))
                            .onChange(of: noteTitle) { _ in saveCurrentNote() }
                        if let note = notes.notes.first(where: { $0.id == noteID }) {
                            Button {
                                togglePinNote(note.id)
                            } label: {
                                Image(systemName: note.isPinned ? "pin.fill" : "pin")
                                    .foregroundStyle(note.isPinned ? accentColor : Color.secondary)
                            }
                            .buttonStyle(.borderless)
                            .help(note.isPinned ? utilityText("Открепить", "Unpin") : utilityText("Закрепить", "Pin"))
                            Button {
                                duplicateNote(note.id)
                            } label: {
                                Image(systemName: "plus.square.on.square")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .help(utilityText("Дублировать", "Duplicate"))
                            Button {
                                exportCurrentNote()
                            } label: {
                                Image(systemName: "square.and.arrow.up")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .help(utilityText("Экспортировать заметку", "Export note"))
                            Button {
                                notePendingDeletion = note
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .help(strings.deleteButton)
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 48)
                    .padding(.bottom, 8)

                    HStack(spacing: 8) {
                        if let note = notes.notes.first(where: { $0.id == noteID }) {
                            if note.isPinned {
                                TagChip(text: utilityText("Закреплено", "Pinned"), systemImage: "pin.fill", color: accentColor)
                            }
                            TagChip(text: strings.notesCharacters(note.body.count), systemImage: "text.alignleft", color: accentColor)
                            TagChip(text: "\(note.wordCount) \(utilityText("слов", "words"))", systemImage: "text.word.spacing", color: .secondary)
                            TagChip(text: "\(strings.notesEdited) \(SpogFormat.dateTime(note.updatedAt))", systemImage: "clock", color: .secondary)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 8)

                    if let note = notes.notes.first(where: { $0.id == noteID }) {
                        HStack(spacing: 6) {
                            Image(systemName: "tag")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                            ForEach(note.tags, id: \.self) { tag in
                                HStack(spacing: 3) {
                                    Text("#\(tag)")
                                        .font(.system(size: 11, weight: .medium))
                                    Button {
                                        removeTagFromCurrentNote(tag)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 8, weight: .bold))
                                    }
                                    .buttonStyle(.plain)
                                }
                                .foregroundStyle(accentColor)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(accentColor.opacity(0.11), in: Capsule())
                            }
                            TextField(utilityText("Добавить тег…", "Add tag…"), text: $noteTagDraft)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5))
                                .frame(width: 112)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.primary.opacity(0.05), in: Capsule())
                                .onSubmit { addTagToCurrentNote() }
                        }
                        .padding(.horizontal, 28)
                        .padding(.bottom, 10)
                    }

                    if let message = noteMessage {
                        statusBanner(message, isError: noteIsError)
                            .padding(.horizontal, 28)
                            .padding(.bottom, 8)
                    }

                    Divider()

                    ZStack(alignment: .topLeading) {
                        if noteBody.isEmpty {
                            Text(strings.notesBodyPlaceholder)
                                .font(.system(size: 14))
                                .foregroundStyle(.tertiary)
                                .padding(.horizontal, 32)
                                .padding(.vertical, 20)
                                .allowsHitTesting(false)
                        }
                        TextEditor(text: $noteBody)
                            .font(.system(size: 14))
                            .lineSpacing(5)
                            .scrollContentBackground(.hidden)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 14)
                            .onChange(of: noteBody) { _ in saveCurrentNote() }
                    }
                } else {
                    VStack(spacing: 12) {
                        IconTile(systemImage: "square.and.pencil", tint: accentColor, size: 50, cornerRadius: 15)
                        Text(strings.notesEmptySelection)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.secondary)
                        Button(strings.notesNew) {
                            createNote()
                        }
                        .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea()
    }

    private func noteFilterChip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? accentColor : Color.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(selected ? accentColor.opacity(0.14) : Color.primary.opacity(0.05))
                )
        }
        .buttonStyle(.plain)
    }

    private func noteListRow(_ note: Note) -> some View {
        let isSelected = selectedNoteID == note.id
        return Button {
            selectedNoteID = note.id
            loadSelectedNote(note.id)
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    if note.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(isSelected ? accentColor : Color.secondary)
                    }
                    Text(note.effectiveTitle.isEmpty ? strings.notesUntitled : note.effectiveTitle)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                Text(note.body.isEmpty ? strings.notesBodyPlaceholder : note.body)
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Text(note.updatedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary.opacity(0.85))
                    if let firstTag = note.tags.first {
                        Text("#\(firstTag)")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(accentColor.opacity(0.9))
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isSelected ? accentColor.opacity(0.14) : Color.clear)
            }
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(accentColor.opacity(0.28), lineWidth: 0.75)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                togglePinNote(note.id)
            } label: {
                Label(
                    note.isPinned ? utilityText("Открепить", "Unpin") : utilityText("Закрепить", "Pin"),
                    systemImage: note.isPinned ? "pin.slash" : "pin"
                )
            }
            Button {
                duplicateNote(note.id)
            } label: {
                Label(utilityText("Дублировать", "Duplicate"), systemImage: "plus.square.on.square")
            }
            Button {
                selectedNoteID = note.id
                loadSelectedNote(note.id)
                exportCurrentNote()
            } label: {
                Label(utilityText("Экспортировать…", "Export…"), systemImage: "square.and.arrow.up")
            }
            Divider()
            Button(role: .destructive) {
                notePendingDeletion = note
            } label: {
                Label(strings.deleteButton, systemImage: "trash")
            }
        }
    }

    private func loadSelectedNote(_ id: UUID?) {
        noteTagDraft = ""
        guard let id, let note = notes.notes.first(where: { $0.id == id }) else {
            noteTitle = ""
            noteBody = ""
            return
        }
        noteTitle = note.title
        noteBody = note.body
    }

    private func createNote() {
        do {
            let created = try notes.addValidated(title: strings.notesUntitled, body: "", date: Date())
            selectedNoteID = created.id
            noteTitle = created.title
            noteBody = ""
            noteIsError = false
            noteMessage = nil
            noteTagDraft = ""
            saveNotes()
        } catch {
            noteIsError = true
            noteMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func saveCurrentNote() {
        guard let id = selectedNoteID,
              let existing = notes.notes.first(where: { $0.id == id }) else { return }
        var updated = existing
        updated.title = noteTitle
        updated.body = noteBody
        updated.updatedAt = Date()
        if updated.isBlank {
            // Keep blank drafts visible until the user deletes the note.
            return
        }
        do {
            try notes.updateValidated(updated)
            noteIsError = false
            noteMessage = nil
            saveNotes()
        } catch NoteError.empty {
            noteIsError = true
            noteMessage = strings.genericError(strings.notesEmptyTitle)
        } catch {
            noteIsError = true
            noteMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func deleteNote(_ note: Note) {
        let removed = notes.remove(id: note.id)
        if removed {
            if selectedNoteID == note.id {
                selectedNoteID = notes.notes.first?.id
                loadSelectedNote(selectedNoteID)
            }
            noteIsError = false
            noteMessage = strings.notesDeleted
            normalizeTagFilter()
            saveNotes()
        } else {
            noteIsError = true
            noteMessage = strings.genericError(strings.notFoundError)
        }
    }

    private func togglePinNote(_ id: UUID) {
        guard let note = notes.notes.first(where: { $0.id == id }) else { return }
        if notes.setPinned(id: id, pinned: !note.isPinned) {
            noteIsError = false
            noteMessage = nil
            saveNotes()
        }
    }

    private func duplicateNote(_ id: UUID) {
        guard let copy = notes.duplicate(id: id) else { return }
        selectedNoteID = copy.id
        loadSelectedNote(copy.id)
        noteIsError = false
        noteMessage = utilityText("Заметка скопирована.", "Note duplicated.")
        saveNotes()
    }

    private func addTagToCurrentNote() {
        let candidate = noteTagDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.isEmpty,
              let id = selectedNoteID,
              let existing = notes.notes.first(where: { $0.id == id }) else { return }
        var updated = existing
        updated.tags = Note.normalizedTags(existing.tags + [candidate])
        do {
            try notes.updateValidated(updated)
            noteTagDraft = ""
            noteIsError = false
            noteMessage = nil
            normalizeTagFilter()
            saveNotes()
        } catch {
            noteIsError = true
            noteMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func removeTagFromCurrentNote(_ tag: String) {
        guard let id = selectedNoteID,
              let existing = notes.notes.first(where: { $0.id == id }) else { return }
        var updated = existing
        updated.tags.removeAll { $0.caseInsensitiveCompare(tag) == .orderedSame }
        do {
            try notes.updateValidated(updated)
            noteIsError = false
            noteMessage = nil
            normalizeTagFilter()
            saveNotes()
        } catch {
            noteIsError = true
            noteMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func normalizeTagFilter() {
        if let filter = noteTagFilter,
           !notes.allTags.contains(where: { $0.caseInsensitiveCompare(filter) == .orderedSame }) {
            noteTagFilter = nil
        }
    }

    private func exportCurrentNote() {
        guard let id = selectedNoteID,
              let note = notes.notes.first(where: { $0.id == id }) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.nameFieldStringValue = "spog-note.md"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let title = note.effectiveTitle.isEmpty ? strings.notesUntitled : note.effectiveTitle
        var content = "# \(title)\n\n"
        if !note.tags.isEmpty {
            content += note.tags.map { "#\($0)" }.joined(separator: " ") + "\n\n"
        }
        content += note.body
        if !content.hasSuffix("\n") { content += "\n" }
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
            noteIsError = false
            noteMessage = utilityText("Заметка экспортирована.", "Note exported.")
        } catch {
            noteIsError = true
            noteMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func saveNotes() {
        do {
            try NotesStore.save(notes, to: notesURL)
        } catch {
            noteIsError = true
            noteMessage = strings.genericError(error.localizedDescription)
        }
    }

    // MARK: - Materials

    private var selectedMaterialFolder: MaterialFolder? {
        guard let id = selectedMaterialID else { return nil }
        return materials.folder(id: id)
    }

    private var materialsView: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    IconTile(systemImage: "folder.fill", tint: accentColor, size: 30, cornerRadius: 9)
                    Text(strings.moduleMaterials)
                        .font(.system(size: 17, weight: .bold))
                    Spacer()
                    Button {
                        addMaterialFolder()
                    } label: {
                        Label(strings.materialsAddFolder, systemImage: "folder.badge.plus")
                            .labelStyle(.iconOnly)
                    }
                    .buttonStyle(SoftPillButtonStyle())
                    .help(strings.materialsAddFolder)
                }
                .padding(.horizontal, 14)
                .padding(.top, 46)
                .padding(.bottom, 12)

                if materials.folders.isEmpty {
                    VStack(spacing: 10) {
                        IconTile(systemImage: "folder", tint: accentColor, size: 44, cornerRadius: 13)
                        Text(strings.materialsEmptyTitle)
                            .font(.system(size: 14, weight: .semibold))
                        Text(strings.materialsEmptySubtitle)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button(strings.materialsAddFolder) {
                            addMaterialFolder()
                        }
                        .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))
                        .padding(.top, 4)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(materials.folders) { folder in
                                materialFolderRow(folder)
                                    .transition(.opacity.combined(with: .move(edge: .leading)))
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.bottom, 12)
                        .animation(listAnimation, value: materials.folders.map(\.id))
                    }
                }
            }
            .frame(width: 250)
            .background {
                VisualEffectBackground(material: .sidebar, blendingMode: .behindWindow)
            }

            Rectangle()
                .fill(Color.primary.opacity(0.06))
                .frame(width: 1)

            VStack(alignment: .leading, spacing: 0) {
                pageHeader(strings.materialsTitle, subtitle: strings.materialsSubtitle)
                    .padding(.horizontal, 28)
                    .padding(.top, 42)
                    .padding(.bottom, 12)

                if let message = materialMessage {
                    statusBanner(message, isError: materialIsError)
                        .padding(.horizontal, 28)
                        .padding(.bottom, 8)
                }

                if let folder = selectedMaterialFolder {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 12) {
                            IconTile(systemImage: folder.category.iconName, tint: folder.category.tint(accent: accentColor), size: 40, cornerRadius: 12)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(folder.name)
                                    .font(.system(size: 17, weight: .bold))
                                Text(folder.path)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                            Button {
                                openInFinder(path: folder.path)
                            } label: {
                                Label(strings.materialsOpenInFinder, systemImage: "arrow.up.forward.app")
                            }
                            .buttonStyle(SoftPillButtonStyle())
                            Button {
                                renameMaterialID = folder.id
                                renameMaterialName = folder.name
                            } label: {
                                Label(strings.materialsRename, systemImage: "pencil")
                                    .labelStyle(.iconOnly)
                            }
                            .buttonStyle(SoftPillButtonStyle())
                            .help(strings.materialsRename)
                            Button {
                                materialPendingRemoval = folder
                            } label: {
                                Label(strings.materialsRemove, systemImage: "trash")
                                    .labelStyle(.iconOnly)
                            }
                            .buttonStyle(SoftPillButtonStyle())
                            .help(strings.materialsRemove)
                        }

                        PillSegmentedControl(
                            options: MaterialCategory.allCases.map { category in
                                PillSegment(value: category, title: category.displayTitle(for: language), icon: category == .submission ? "tray.and.arrow.up" : "book")
                            },
                            selection: Binding(
                                get: { folder.category },
                                set: { newCategory in setMaterialCategory(folderID: folder.id, category: newCategory) }
                            ),
                            tint: accentColor
                        )
                        .fixedSize()

                        if let error = materialEntriesError {
                            Text(error)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(SpogTheme.danger)
                        } else if materialEntries.isEmpty {
                            VStack(spacing: 12) {
                                IconTile(systemImage: "folder", tint: accentColor, size: 48, cornerRadius: 14)
                                Text(FileManager.default.fileExists(atPath: folder.path) ? strings.materialsEmptyFolder : strings.materialsMissingFolder)
                                    .font(.system(size: 14, weight: .semibold))
                                if FileManager.default.fileExists(atPath: folder.path) {
                                    Text(strings.materialsEmptyFolderSub)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            HStack(spacing: 8) {
                                Text(strings.materialsItemsCount(materialEntries.count))
                                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(.secondary)
                                Spacer()
                            }
                            ScrollView {
                                LazyVStack(spacing: 8) {
                                    ForEach(materialEntries) { entry in
                                        materialEntryRow(entry)
                                            .transition(.opacity.combined(with: .move(edge: .trailing)))
                                    }
                                }
                                .padding(.bottom, 18)
                                .animation(listAnimation, value: materialEntries.map(\.id))
                            }
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 4)
                } else {
                    emptyState(
                        icon: "folder",
                        title: strings.materialsEmptyTitle,
                        subtitle: strings.materialsEmptySubtitle
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .onAppear {
            loadMaterialEntries(selectedMaterialID)
        }
    }

    private func materialFolderRow(_ folder: MaterialFolder) -> some View {
        let isSelected = selectedMaterialID == folder.id
        return Button {
            selectedMaterialID = folder.id
            loadMaterialEntries(folder.id)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: folder.category.iconName)
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 20)
                    .foregroundStyle(isSelected ? Color.white : folder.category.tint(accent: accentColor))
                VStack(alignment: .leading, spacing: 2) {
                    Text(folder.name)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .lineLimit(1)
                    Text(strings.materialsCategoryBadge(folder.category))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.8) : Color.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(
                            accentColor
                        )
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                openInFinder(path: folder.path)
            } label: {
                Label(strings.materialsOpenInFinder, systemImage: "arrow.up.forward.app")
            }
            Button {
                renameMaterialID = folder.id
                renameMaterialName = folder.name
            } label: {
                Label(strings.materialsRename, systemImage: "pencil")
            }
            Button {
                copyPath(folder.path)
            } label: {
                Label(strings.materialsCopyPath, systemImage: "doc.on.doc")
            }
            Button(role: .destructive) {
                materialPendingRemoval = folder
            } label: {
                Label(strings.materialsRemove, systemImage: "trash")
            }
        }
    }

    private func materialEntryRow(_ entry: MaterialEntry) -> some View {
        var parts: [String] = []
        if entry.isDirectory {
            parts.append(strings.moduleMaterials)
        } else if let size = entry.size {
            parts.append(ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
        }
        if let modified = entry.modified {
            parts.append(SpogFormat.dateTime(modified))
        }
        let description = parts.joined(separator: " · ")
        let icon: String = {
            if entry.isDirectory { return "folder.fill" }
            let ext = entry.url.pathExtension.lowercased()
            switch ext {
            case "pdf": return "doc.richtext.fill"
            case "png", "jpg", "jpeg", "heic", "gif", "webp": return "photo.fill"
            case "mp4", "mov", "m4v": return "video.fill"
            case "key", "pptx", "ppt": return "rectangle.on.rectangle.angled"
            case "doc", "docx", "txt", "md", "rtf": return "doc.text.fill"
            case "xls", "xlsx", "csv", "numbers": return "tablecells.fill"
            case "zip", "rar", "7z": return "archivebox.fill"
            default: return "doc.fill"
            }
        }()
        return HStack(spacing: 11) {
            IconTile(systemImage: icon, tint: entry.isDirectory ? accentColor : .secondary, size: 34, cornerRadius: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name)
                    .font(.system(size: 13.5, weight: .semibold))
                    .lineLimit(1)
                Text(description)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            Button {
                openMaterialEntry(entry)
            } label: {
                Image(systemName: "arrow.up.forward.app")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
                    .background(Color.primary.opacity(0.05), in: Circle())
            }
            .buttonStyle(.plain)
            .help(strings.materialsOpenInFinder)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .glassCard(padding: 0, radius: 13)
        .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .onTapGesture(count: 2) {
            openMaterialEntry(entry)
        }
        .contextMenu {
            Button {
                openMaterialEntry(entry)
            } label: {
                Label(strings.materialsOpenInFinder, systemImage: "arrow.up.forward.app")
            }
            Button {
                copyPath(entry.url.path)
            } label: {
                Label(strings.materialsCopyPath, systemImage: "doc.on.doc")
            }
        }
    }

    private func addMaterialFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = strings.materialsAddFolder
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let bookmark = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
        do {
            let folder = try materials.addFolder(
                name: url.lastPathComponent,
                path: url.path,
                category: .submission,
                bookmark: bookmark
            )
            selectedMaterialID = folder.id
            materialIsError = false
            materialMessage = strings.materialsAdded(folder.name)
            saveMaterials()
            loadMaterialEntries(folder.id)
        } catch MaterialError.emptyName {
            materialIsError = true
            materialMessage = strings.materialsEmptyNameError
        } catch MaterialError.emptyPath {
            materialIsError = true
            materialMessage = strings.materialsEmptyPathError
        } catch MaterialError.duplicate {
            materialIsError = true
            materialMessage = strings.materialsDuplicateError
        } catch {
            materialIsError = true
            materialMessage = strings.materialsSaveFailed(error.localizedDescription)
        }
    }

    private func saveMaterialRename() {
        guard let id = renameMaterialID else { return }
        do {
            try materials.rename(id: id, name: renameMaterialName)
            renameMaterialID = nil
            materialIsError = false
            materialMessage = strings.materialsRenamed(renameMaterialName.trimmingCharacters(in: .whitespacesAndNewlines))
            saveMaterials()
        } catch MaterialError.emptyName {
            materialIsError = true
            materialMessage = strings.materialsEmptyNameError
            renameMaterialID = nil
        } catch MaterialError.notFound {
            materialIsError = true
            materialMessage = strings.materialsNotFoundError
            renameMaterialID = nil
        } catch {
            materialIsError = true
            materialMessage = strings.materialsSaveFailed(error.localizedDescription)
            renameMaterialID = nil
        }
    }

    private func setMaterialCategory(folderID: UUID, category: MaterialCategory) {
        do {
            try materials.setCategory(id: folderID, category: category)
            materialIsError = false
            materialMessage = nil
            saveMaterials()
        } catch {
            materialIsError = true
            materialMessage = strings.materialsNotFoundError
        }
    }

    private func removeMaterial(_ folder: MaterialFolder) {
        guard materials.remove(id: folder.id) else {
            materialIsError = true
            materialMessage = strings.materialsNotFoundError
            return
        }
        if selectedMaterialID == folder.id {
            selectedMaterialID = materials.folders.first?.id
            loadMaterialEntries(selectedMaterialID)
        }
        materialIsError = false
        materialMessage = strings.materialsRemoved
        saveMaterials()
    }

    private func loadMaterialEntries(_ id: UUID?) {
        materialEntries = []
        materialEntriesError = nil
        guard let id, let folder = materials.folder(id: id) else { return }
        let url = URL(fileURLWithPath: folder.path)
        let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
        guard isDirectory else {
            materialEntriesError = strings.materialsMissingFolder
            return
        }
        do {
            let urls = try FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
            )
            let entries = try urls.map { child -> MaterialEntry in
                let values = try child.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey])
                return MaterialEntry(
                    url: child,
                    isDirectory: values.isDirectory ?? false,
                    size: values.fileSize.map { Int64($0) },
                    modified: values.contentModificationDate
                )
            }
            materialEntries = entries.sorted { lhs, rhs in
                if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
        } catch {
            materialEntriesError = strings.materialsReadFailed(error.localizedDescription)
        }
    }

    private func saveMaterials() {
        do {
            try MaterialsStore.save(materials, to: materialsURL)
        } catch {
            materialIsError = true
            materialMessage = strings.materialsSaveFailed(error.localizedDescription)
        }
    }

    private func saveWork() {
        do {
            try WorkStore.save(work, to: workURL)
        } catch {
            workIsError = true
            workMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func openMaterialEntry(_ entry: MaterialEntry) {
        if entry.isDirectory {
            openInFinder(path: entry.url.path)
        } else if FileManager.default.fileExists(atPath: entry.url.path) {
            NSWorkspace.shared.open(entry.url)
        } else {
            materialIsError = true
            materialMessage = strings.materialsMissingFolder
        }
    }

    private func copyPath(_ path: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(path, forType: .string)
        materialIsError = false
        materialMessage = strings.materialsCopied
    }

    private func openInFinder(path: String) {
        let url = URL(fileURLWithPath: path)
        if FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            materialIsError = true
            materialMessage = strings.materialsMissingFolder
        }
    }

    // MARK: - Work

    private var workView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeader(strings.moduleWork, subtitle: strings.workSubtitle)

                if let message = workMessage {
                    statusBanner(message, isError: workIsError)
                        .glassCard(padding: 10, radius: 12)
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        TextField(strings.workItemName, text: $workName)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .onSubmit { addWorkItem() }
                        Button {
                            addWorkItem()
                        } label: {
                            Label(strings.workAdd, systemImage: "plus")
                        }
                        .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))
                        .disabled(workName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    HStack(spacing: 10) {
                        Toggle(strings.workHasDeadline, isOn: $workHasDeadline)
                            .toggleStyle(.switch)
                            .controlSize(.small)
                        if workHasDeadline {
                            DatePicker(strings.workDeadline, selection: $workDeadline, displayedComponents: [.date, .hourAndMinute])
                                .labelsHidden()
                                .datePickerStyle(.compact)
                        }
                        Spacer()
                    }
                }
                .glassCard(padding: 14, radius: 16)

                if work.items.isEmpty {
                    VStack(spacing: 10) {
                        IconTile(systemImage: "briefcase.fill", tint: accentColor, size: 46, cornerRadius: 14)
                        Text(strings.workNoItemsTitle)
                            .font(.system(size: 15, weight: .semibold))
                        Text(strings.workNoItemsSubtitle)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 420)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 26)
                    .glassCard(padding: 22, radius: 18)
                } else {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(work.items) { item in
                            workItemCard(item)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .animation(listAnimation, value: work.items.map(\.id))
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 42)
            .padding(.bottom, 30)
            .frame(maxWidth: 920, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func workItemCard(_ item: WorkItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name)
                        .font(.system(size: 14.5, weight: .semibold))
                    if let deadline = item.deadline {
                        let phrase = duePhrase(for: deadline, now: now, strings: strings)
                        TagChip(text: phrase.text, systemImage: "calendar", color: phrase.color)
                    } else {
                        TagChip(text: strings.workNoDeadline, systemImage: "calendar", color: .secondary)
                    }
                }
                Spacer(minLength: 8)
                Button(role: .destructive) {
                    work.removeItem(id: item.id)
                    saveWork()
                    if selectedWorkItemID == item.id { selectedWorkItemID = nil }
                } label: {
                    Label(strings.workDeleteItem, systemImage: "trash")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(SoftPillButtonStyle())
                .help(strings.workDeleteItem)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text(strings.workComments)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                if item.comments.isEmpty {
                    Text(strings.workNoComments)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.tertiary)
                } else {
                    ForEach(item.comments) { comment in
                        HStack(alignment: .top, spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(comment.text)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .textSelection(.enabled)
                                Text(SpogFormat.dateTime(comment.createdAt))
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.tertiary)
                            }
                            Spacer(minLength: 4)
                            Button {
                                work.removeComment(itemID: item.id, commentID: comment.id)
                                saveWork()
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help(strings.workDeleteComment)
                        }
                        .padding(.vertical, 2)
                    }
                }
                HStack(spacing: 8) {
                    TextField(strings.workCommentPlaceholder, text: Binding(
                        get: { workCommentDrafts[item.id] ?? "" },
                        set: { workCommentDrafts[item.id] = $0 }
                    ))
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .onSubmit { addWorkComment(to: item.id) }
                    Button(strings.workAddComment) {
                        addWorkComment(to: item.id)
                    }
                    .buttonStyle(SoftPillButtonStyle())
                    .disabled((workCommentDrafts[item.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .glassCard(padding: 14, radius: 16)
    }

    private func addWorkItem() {
        let deadline = workHasDeadline ? workDeadline : nil
        guard work.addItem(name: workName, deadline: deadline) != nil else { return }
        workName = ""
        workHasDeadline = false
        workIsError = false
        workMessage = nil
        saveWork()
    }

    private func addWorkComment(to itemID: UUID) {
        let draft = (workCommentDrafts[itemID] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !draft.isEmpty else { return }
        workCommentDrafts[itemID] = ""
        work.addComment(itemID: itemID, text: draft)
        workIsError = false
        workMessage = strings.workCommentAdded
        saveWork()
    }

    // MARK: - Displays

    private var displaysView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeader(strings.moduleDisplays, subtitle: strings.displaysSubtitle)

                if let message = displayMessage {
                    statusBanner(message, isError: displayIsError)
                        .glassCard(padding: 10, radius: 12)
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        TextField(strings.displaysNamePlaceholder, text: $displayPresetName)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .onSubmit { saveCurrentDisplayPreset() }
                        Button(strings.displaysSave) {
                            saveCurrentDisplayPreset()
                        }
                        .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))
                        .disabled(displayPresetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    let current = DisplayManager.currentPlacements()
                    HStack(spacing: 6) {
                        Image(systemName: "display")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text(strings.displaysCurrent)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text(current.isEmpty ? strings.displaysNoDisplays : current.map(\.name).joined(separator: ", "))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                }
                .glassCard(padding: 14, radius: 16)

                if displayPresets.presets.isEmpty {
                    VStack(spacing: 10) {
                        IconTile(systemImage: "display", tint: accentColor, size: 46, cornerRadius: 14)
                        Text(strings.displaysEmptyTitle)
                            .font(.system(size: 15, weight: .semibold))
                        Text(strings.displaysEmptySubtitle)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 440)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 26)
                    .glassCard(padding: 22, radius: 18)
                } else {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(displayPresets.presets) { preset in
                            displayPresetCard(preset)
                        }
                    }
                }

                Text(strings.displaysHint)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, 28)
            .padding(.top, 42)
            .padding(.bottom, 30)
            .frame(maxWidth: 920, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func displayPresetCard(_ preset: DisplayPreset) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                IconTile(systemImage: "display", tint: accentColor, size: 30, cornerRadius: 9)
                VStack(alignment: .leading, spacing: 1) {
                    Text(preset.name)
                        .font(.system(size: 14.5, weight: .semibold))
                    Text(strings.displaysPlacements(preset.placements.count))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Button(strings.displaysApply) {
                    applyDisplayPreset(preset)
                }
                .buttonStyle(PrimaryPillButtonStyle(tint: accentColor))
                Button(role: .destructive) {
                    displayPresets.removePreset(id: preset.id)
                    saveDisplayPresets()
                    displayIsError = false
                    displayMessage = strings.displaysDeleted
                } label: {
                    Label(strings.displaysDelete, systemImage: "trash")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(SoftPillButtonStyle())
                .help(strings.displaysDelete)
            }
            HStack(spacing: 8) {
                ForEach(preset.placements, id: \.self) { placement in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(placement.name.isEmpty ? "Display \(placement.displayID)" : placement.name)
                            .font(.system(size: 11.5, weight: .semibold))
                            .lineLimit(1)
                        Text("x: \(placement.originX), y: \(placement.originY)")
                            .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                Spacer(minLength: 0)
            }
        }
        .glassCard(padding: 14, radius: 16)
    }

    private func saveCurrentDisplayPreset() {
        let name = displayPresetName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            displayIsError = true
            displayMessage = strings.displaysNameRequired
            return
        }
        let placements = DisplayManager.currentPlacements()
        guard !placements.isEmpty else {
            displayIsError = true
            displayMessage = strings.displaysNoDisplays
            return
        }
        do {
            _ = try displayPresets.addPreset(name: name, placements: placements)
            displayPresetName = ""
            saveDisplayPresets()
            displayIsError = false
            displayMessage = strings.displaysSaved
        } catch DisplayPresetError.duplicateName {
            displayIsError = true
            displayMessage = strings.displaysDuplicateName
        } catch {
            displayIsError = true
            displayMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func applyDisplayPreset(_ preset: DisplayPreset) {
        do {
            let applied = try DisplayManager.apply(preset.placements)
            if applied == 0 {
                displayIsError = true
                displayMessage = strings.displaysApplyNoMatch
            } else {
                displayIsError = false
                displayMessage = strings.displaysApplied
            }
        } catch {
            displayIsError = true
            displayMessage = strings.displaysApplyFailed(error.localizedDescription)
        }
    }

    private func saveDisplayPresets() {
        do {
            try DisplayPresetStore.save(displayPresets, to: displaysURL)
        } catch {
            displayIsError = true
            displayMessage = strings.genericError(error.localizedDescription)
        }
    }

    // MARK: - Settings

    private var guideView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                pageHeader(strings.guideTitle, subtitle: strings.guideSubtitle)

                settingsCard(title: strings.guideModules) {
                    ForEach(AppModule.allCases, id: \.self) { module in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: module.guideIconName)
                                .foregroundStyle(accentColor)
                                .frame(width: 20)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(module.displayTitle(for: language))
                                        .font(.subheadline.weight(.medium))
                                    if !settings.isEnabled(module) {
                                        Text(strings.settingsShortcutDisabled)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(.quaternary, in: Capsule())
                                    }
                                }
                                Text(strings.moduleDescription(module))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        if module != AppModule.allCases.last {
                            Divider()
                        }
                    }
                }

                settingsCard(title: strings.guideCommands) {
                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
                        GridRow {
                            Text(strings.guideCommand)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(strings.guideShortcut)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(strings.guideWhatItDoes)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        Divider()
                        ForEach(AppCommand.allCases, id: \.self) { command in
                            GridRow(alignment: .top) {
                                Text(command.title(for: language))
                                    .font(.subheadline.weight(.medium))
                                Text(settings.shortcuts.binding(for: command)?.display ?? strings.guideOff)
                                    .font(.subheadline.monospaced())
                                    .foregroundStyle(settings.shortcuts.binding(for: command) == nil ? .secondary : .primary)
                                Text(command.details(for: language))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    HStack {
                        Text(strings.guideCustomize)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(strings.guideOpenSettings) {
                            selectedSection = .settings
                        }
                    }
                }

                settingsCard(title: strings.guideTips) {
                    VStack(alignment: .leading, spacing: 10) {
                        guideTipRow(strings.guideTip1, icon: "keyboard", tint: accentColor)
                        guideTipRow(strings.guideTip2, icon: "folder.badge.plus", tint: accentColor)
                        guideTipRow(strings.guideTip3, icon: "clock", tint: accentColor)
                        guideTipRow(strings.guideTip4, icon: "power", tint: accentColor)
                    }
                }

                settingsCard(title: utilityText("Здоровье и разминка", "Health & warm-up")) {
                    EyeExerciseGuideCard(language: language, onStart: {
                        selectedSection = .focus
                        focusTab = .eyeRest
                        showEyeGuide = true
                    })
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 42)
            .padding(.bottom, 30)
            .frame(maxWidth: 780, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func appearanceIcon(_ mode: AppearanceMode) -> String {
        switch mode {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    private func guideTipRow(_ text: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            IconTile(systemImage: icon, tint: tint, size: 28, cornerRadius: 8)
            Text(text)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }

    private var settingsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                pageHeader(strings.settingsTitle, subtitle: strings.settingsSubtitle)

                if let message = settingsMessage {
                    statusBanner(message, isError: settingsIsError)
                }

                settingsCard(title: strings.settingsModules) {
                    ForEach(AppModule.allCases, id: \.self) { module in
                        HStack(alignment: .center, spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(module.displayTitle(for: language))
                                    .font(.system(size: 13, weight: .medium))
                                Text(strings.moduleDescription(module))
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                            Toggle("", isOn: Binding(
                                get: { settings.isEnabled(module) },
                                set: { setModule(module, enabled: $0) }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                        }
                        .padding(.vertical, 2)
                        if module != AppModule.allCases.last {
                            Divider()
                        }
                    }
                }

                settingsCard(title: utilityText("Главная", "Home")) {
                    Toggle(utilityText("Показывать цитату дня", "Show daily quote"), isOn: $showDailyQuote)
                }

                notchSettingsCard
                assistantSettingsCard

                settingsCard(title: strings.settingsAppearance) {
                    PillSegmentedControl(
                        options: AppearanceMode.allCases.map { mode in
                            PillSegment(value: mode, title: mode.displayTitle(for: language), icon: appearanceIcon(mode))
                        },
                        selection: Binding(
                            get: { settings.appearance },
                            set: { settings.appearance = $0; saveSettings() }
                        ),
                        tint: accentColor
                    )
                    .fixedSize()

                    Divider().padding(.vertical, 2)

                    appScaleSetting
                }

                settingsCard(title: strings.settingsLayout) {
                    HStack(spacing: 12) {
                        Text(strings.settingsLayoutPosition)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                        PillSegmentedControl(
                            options: LayoutPreset.allCases.map { preset in
                                PillSegment(value: preset, title: preset.displayName(for: language))
                            },
                            selection: Binding(
                                get: { settings.layout.sidebarPosition },
                                set: { newValue in
                                    updateLayout { $0.sidebarPosition = newValue }
                                    sidebarPosition = newValue
                                }
                            ),
                            tint: accentColor
                        )
                        .fixedSize()
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 12) {
                        Text(strings.settingsLayoutWidth)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                        Slider(
                            value: Binding(
                                get: { Double(sidebarWidth) },
                                set: { newValue in
                                    let width = Int(newValue.rounded())
                                    sidebarWidth = width
                                    updateLayout { $0.sidebarWidth = width }
                                }
                            ),
                            in: 180...400,
                            step: 4
                        )
                        .disabled(settings.layout.sidebarPosition == .sidebarBottom)
                        Text("\(sidebarWidth)")
                            .font(.system(size: 12, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 34, alignment: .trailing)
                    }
                }

                settingsCard(title: strings.settingsPalette) {
                    HStack(spacing: 12) {
                        ForEach(AccentPalette.allCases, id: \.self) { palette in
                            let isSelected = settings.accentPalette == palette
                            Button {
                                settings.accentPalette = palette
                                saveSettings()
                            } label: {
                                VStack(spacing: 7) {
                                    ZStack {
                                        Circle()
                                            .fill(palette.color)
                                            .frame(width: 26, height: 26)
                                        if isSelected {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 11, weight: .heavy))
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .padding(3)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(palette.color.opacity(isSelected ? 0.8 : 0), lineWidth: 2)
                                    )
                                    Text(palette.displayTitle(for: language))
                                        .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                                        .foregroundStyle(isSelected ? .primary : .secondary)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                            .help(palette.displayTitle(for: language))
                        }
                    }
                }

                settingsCard(title: strings.settingsShortcuts) {
                    Text(strings.settingsShortcutsHint)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    ForEach(AppCommand.allCases, id: \.self) { command in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .center, spacing: 10) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(command.title(for: language))
                                        .font(.subheadline.weight(.medium))
                                    Text(command.details(for: language))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                                Spacer(minLength: 8)
                                ShortcutEditor(
                                    strings: strings,
                                    current: settings.shortcuts.binding(for: command),
                                    onCommit: { binding in
                                        setShortcut(binding, for: command)
                                    }
                                )
                            }
                        }
                        if command != AppCommand.allCases.last {
                            Divider()
                        }
                    }

                    HStack {
                        Spacer()
                        Button(strings.settingsShortcutsReset) {
                            settings.shortcuts.resetToDefaults()
                            settingsIsError = false
                            settingsMessage = strings.settingsShortcutsResetDone
                            saveSettings()
                        }
                    }
                }

                settingsCard(title: strings.settingsLanguage) {
                    HStack(spacing: 12) {
                        PillSegmentedControl(
                            options: [
                                PillSegment(value: AppLanguage.ru, title: "Русский"),
                                PillSegment(value: AppLanguage.en, title: "English"),
                            ],
                            selection: Binding(
                                get: { language },
                                set: { newValue in
                                    guard newValue != language else { return }
                                    language = newValue
                                    settings.language = newValue
                                    saveSettings()
                                }
                            ),
                            tint: accentColor
                        )
                        .fixedSize()
                        Spacer()
                        Text(newValueHint)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                }

                settingsCard(title: utilityText("Заметки и расписание", "Notes and schedule")) {
                    HStack {
                        Button(utilityText("Экспорт заметок…", "Export notes…")) { exportUtilityFile(notes, name: "spog-notes.json") }
                        Button(utilityText("Импорт заметок…", "Import notes…")) {
                            pendingNotesImport = readUtilityFile(NotesCollection.self)
                        }
                    }
                    HStack {
                        Button(utilityText("Экспорт расписания…", "Export schedule…")) { exportUtilityFile(schedule, name: "spog-schedule.json") }
                        Button(utilityText("Импорт расписания…", "Import schedule…")) {
                            pendingScheduleImport = readUtilityFile(ClassSchedule.self)
                        }
                    }
                }

                settingsCard(title: strings.settingsData) {
                    Text(strings.settingsDataHint)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        Button(strings.settingsExport) {
                            exportPlanner()
                        }
                        .buttonStyle(SoftPillButtonStyle())
                        Button(strings.settingsExportBackup) {
                            exportBackup()
                        }
                        .buttonStyle(SoftPillButtonStyle())
                        Button(strings.settingsImportBackup) {
                            chooseImportBackup()
                        }
                        .buttonStyle(SoftPillButtonStyle())
                        Button(strings.settingsOpenFolder) {
                            openDataFolder()
                        }
                        .buttonStyle(SoftPillButtonStyle())
                        Spacer()
                        Button(role: .destructive) {
                            confirmDeleteAll = true
                        } label: {
                            Text(strings.settingsDeleteAll)
                        }
                        .buttonStyle(SoftPillButtonStyle())
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 42)
            .padding(.bottom, 30)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func settingsCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 15, weight: .bold))
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 18, radius: 18)
    }

    private func setModule(_ module: AppModule, enabled: Bool) {
        settings.setModule(module, enabled: enabled)
        saveSettings()
        if !enabled {
            if selectedSection == .planner && module == .planner { selectedSection = .home }
            if selectedSection == .focus && module == .focus { selectedSection = .home }
            if selectedSection == .notes && module == .notes { selectedSection = .home }
            if selectedSection == .materials && module == .materials { selectedSection = .home }
            if selectedSection == .work && module == .work { selectedSection = .home }
            if selectedSection == .displays && module == .displays { selectedSection = .home }
        }
    }

    private func setShortcut(_ binding: ShortcutBinding?, for command: AppCommand) {
        if let binding {
            if !binding.isUsable {
                settings.shortcuts.set(nil, for: command)
                saveSettings()
                return
            }
            if let other = settings.shortcuts.command(using: binding, excluding: command) {
                settingsIsError = true
                settingsMessage = strings.settingsShortcutConflict(other.title(for: language))
                return
            }
        }
        settings.shortcuts.set(binding, for: command)
        saveSettings()
    }

    private func updateLayout(_ mutate: (inout LayoutSettings) -> Void) {
        var updated = settings.layout
        mutate(&updated)
        settings.layout = updated.clamped()
        saveSettings()
    }

    private var notchSettingsCard: some View {
        settingsCard(title: utilityText("Чёлка", "Notch island")) {
            Text(utilityText(
                "Плавающая панель у верхнего края экрана с таймером фокуса, задачами, быстрой заметкой и переходами. На Mac с вырезом она совпадает с чёлкой, на остальных появляется по выбранному действию.",
                "A floating panel at the top edge with the focus timer, tasks, a quick note and shortcuts. On notched Macs it aligns with the notch; on others it appears from the trigger you choose."
            ))
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(.secondary)

            Toggle(utilityText("Включить чёлку", "Enable notch island"), isOn: Binding(
                get: { settings.notch.isEnabled },
                set: { newValue in
                    var updated = settings.notch
                    updated.isEnabled = newValue
                    settings.notch = updated
                    saveSettings()
                }
            ))
            .toggleStyle(.switch)
            .controlSize(.small)

            Divider()

            ForEach(NotchTrigger.allCases) { trigger in
                Toggle(isOn: Binding(
                    get: { settings.notch.isTriggerEnabled(trigger) },
                    set: { newValue in
                        var updated = settings.notch
                        updated.setTrigger(trigger, enabled: newValue)
                        settings.notch = updated
                        saveSettings()
                        notch.refreshAccessibility()
                    }
                )) {
                    HStack(alignment: .center, spacing: 10) {
                        Image(systemName: notchTriggerIcon(trigger))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(accentColor)
                            .frame(width: 20)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(trigger.displayTitle(for: language))
                                .font(.system(size: 12.5, weight: .medium))
                            Text(trigger.details(for: language))
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(!settings.notch.isEnabled)
            }

            if settings.notch.isEnabled && settings.notch.isTriggerEnabled(.fourFingerSwipe) {
                let gestureReady = notch.accessibilityTrusted && notch.gestureTapInstalled
                HStack(spacing: 10) {
                    Image(systemName: gestureReady ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(gestureReady ? Color.secondary : SpogTheme.danger)
                    Text(gestureReady
                         ? utilityText("Доступ «Универсальный доступ» выдан — свайп работает.", "Accessibility access granted — swipe works.")
                         : utilityText("Для свайпа нужен доступ «Универсальный доступ» в системных настройках. Приложение только слушает свайп и ничего не отправляет.", "The swipe needs Accessibility access in System Settings. The app only listens for the swipe and sends nothing."))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    if !notch.accessibilityTrusted {
                        Button(utilityText("Разрешить…", "Grant access…")) {
                            notch.requestAccessibility()
                        }
                        .buttonStyle(SoftPillButtonStyle())
                    }
                }
            }

            HStack(spacing: 10) {
                Button(utilityText("Показать сейчас", "Show now")) {
                    notch.expandOnCurrentScreen()
                }
                .buttonStyle(SoftPillButtonStyle())
                Text(utilityText("Также можно из меню «Разделы»: ⌥⌘N", "Also from the Sections menu: ⌥⌘N"))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
        }
        .animation(listAnimation, value: settings.notch)
    }

    private func notchTriggerIcon(_ trigger: NotchTrigger) -> String {
        switch trigger {
        case .topCenter: return "rectangle.topthird.inset.filled"
        case .topLeft: return "arrow.up.left.square"
        case .topRight: return "arrow.up.right.square"
        case .bottomLeft: return "arrow.down.left.square"
        case .bottomRight: return "arrow.down.right.square"
        case .fourFingerSwipe: return "hand.draw.fill"
        }
    }

    private func startNotch() {
        notch.configure(
            language: language,
            accent: notchAccent,
            onToggleFocus: { toggleFocusFromNotch() },
            onOpen: { destination in openFromNotch(destination) },
            onSaveNote: { text in addQuickNote(text) },
            onRequestAccessibility: { notch.requestAccessibility() },
            onSchedule: {
                guard settings.isEnabled(.planner) else { return }
                plannerTab = .schedule
                selectedSection = .planner
                notch.collapse()
                openMainWindow()
            }
        )
        notch.setSettings(settings.notch)
        notch.start()
        syncNotchData()
    }

    private func toggleFocusFromNotch() {
        guard settings.isEnabled(.focus) else { return }
        if focusSession.isRunning {
            focusSession.pause()
        } else {
            focusSession.start()
        }
        syncNotchData()
    }

    private func openFromNotch(_ destination: NotchDestination) {
        switch destination {
        case .home:
            selectedSection = .home
        case .planner:
            guard settings.isEnabled(.planner) else { return }
            selectedSection = .planner
        case .focus:
            guard settings.isEnabled(.focus) else { return }
            selectedSection = .focus
        case .notes:
            guard settings.isEnabled(.notes) else { return }
            selectedSection = .notes
        case .work:
            guard settings.isEnabled(.work) else { return }
            selectedSection = .work
        case .clipboard:
            selectedSection = .clipboard
        case .settings:
            selectedSection = .settings
        }
        if destination == .planner {
            plannerTab = .tasks
            selectedFilter = .all
            plannerSearch = ""
        }
        if destination == .focus { focusTab = .focus }
        notch.collapse()
        openMainWindow()
    }

    private var nextClassLine: String? {
        guard settings.isEnabled(.planner) else { return nil }
        let minutes = SpogFormat.minutes(of: now)
        guard let meeting = schedule.meetings(on: now).first(where: { $0.endMinutes > minutes }) else { return nil }
        let current = meeting.startMinutes <= minutes
        let label = current ? utilityText("Сейчас", "Now") : utilityText("Далее", "Next")
        let time = SpogFormat.time(current ? meeting.endMinutes : meeting.startMinutes)
        return [label, meeting.course, meeting.room, current ? utilityText("до ", "until ") + time : time]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func syncNotchData() {
        guard settings.notch.isEnabled else { return }
        let summaries = (settings.isEnabled(.planner) ? priorityTasks : []).prefix(3).map { task in
            NotchTaskSummary(
                id: task.id,
                title: task.title,
                course: task.course,
                due: duePhrase(for: task.dueDate, now: now, strings: strings).text
            )
        }
        let line = nextClassLine
        if notch.model.classLine != line { notch.model.classLine = line }
        notch.updateContent(
            language: language,
            accent: notchAccent,
            focusRunning: focusSession.isRunning,
            focusRemainingSeconds: focusSession.remainingSeconds,
            focusTotalSeconds: focusSession.totalSeconds,
            focusPhaseTitle: focusSession.phase.displayTitle(for: language),
            focusTaskTitle: settings.isEnabled(.planner) ? (selectedFocusTask?.title ?? strings.focusNoTask) : strings.focusNoTask,
            tasks: summaries,
            now: now,
            modules: NotchModuleAvailability(
                focus: settings.isEnabled(.focus),
                planner: settings.isEnabled(.planner),
                notes: settings.isEnabled(.notes),
                work: settings.isEnabled(.work),
                clipboard: true,
                clipboardActive: clipboard.enabled && !clipboard.paused
            )
        )
    }

    // MARK: - Assistant

    private var assistantView: some View {
        AssistantPanel(
            store: assistant,
            settings: settings.assistant,
            language: language,
            accent: accentColor,
            onOpenSettings: { selectedSection = .settings }
        )
    }

    private func startAssistant() {
        assistantKeyDraft = assistant.apiKey
        syncAssistant()
    }

    private func startMirror() {
        syncMirror()
    }

    private func syncMirror() {
        mirror.configure(
            language: language,
            accent: accentColor,
            isMirrored: settings.mirror.isMirrored,
            onMirrorChange: { newValue in
                var updated = settings.mirror
                updated.isMirrored = newValue
                guard updated != settings.mirror else { return }
                settings.mirror = updated
                saveSettings()
            }
        )
    }

    private func syncAssistant() {
        assistant.configure(
            settings: settings.assistant,
            language: language,
            contextProvider: { assistantContext() }
        )
        assistantOrb.configure(language: language, accent: accentColor, onOpen: {
            selectedSection = .assistant
            openMainWindow()
        })
        assistantOrb.update(enabled: settings.assistant.isEnabled && settings.assistant.showOrb)
    }

    private func assistantContext() -> AssistantContext {
        let taskLines = priorityTasks.prefix(6).map { task in
            "\(task.title) (\(task.course)) — \(duePhrase(for: task.dueDate, now: now, strings: strings).text)"
        }
        let noteLines = notes.notes.prefix(5).map { note in
            let title = note.effectiveTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            let body = note.body
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .prefix(160)
            if title.isEmpty { return String(body) }
            return body.isEmpty ? title : "\(title): \(body)"
        }
        let focusLine: String? = focusSession.isRunning || focusSession.remainingSeconds < focusSession.totalSeconds
            ? "\(focusSession.phase.displayTitle(for: language)) — \(formattedTime(focusSession.remainingSeconds))"
            : nil
        return AssistantContext(taskLines: taskLines, noteLines: noteLines, focusLine: focusLine)
    }

    private var assistantSettingsCard: some View {
        settingsCard(title: utilityText("ИИ-помощник", "AI assistant")) {
            Text(utilityText(
                "Личный помощник для учёбы и дел: объяснит тему, разобьёт задачу на шаги, поможет составить план. Выключен по умолчанию — включи и выбери провайдера. Сообщения уходят только ему и только по кнопке «Отправить».",
                "A personal helper for study and errands: explains a topic, breaks a task into steps, helps plan the day. Off by default — turn it on and choose a provider. Messages go only to that provider when you press Send."
            ))
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            Toggle(utilityText("Включить помощника", "Enable assistant"), isOn: Binding(
                get: { settings.assistant.isEnabled },
                set: { newValue in
                    var updated = settings.assistant
                    updated.isEnabled = newValue
                    settings.assistant = updated
                    saveSettings()
                    syncAssistant()
                }
            ))
            .toggleStyle(.switch)
            .controlSize(.small)

            if settings.assistant.isEnabled {
                Divider()

                VStack(alignment: .leading, spacing: 5) {
                    Text(utilityText("Провайдер", "Provider"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    PillSegmentedControl(
                        options: AssistantProviderPreset.allCases.map { preset in
                            PillSegment(value: preset, title: preset.title(for: language))
                        },
                        selection: Binding(
                            get: { settings.assistant.preset },
                            set: { newValue in
                                var updated = settings.assistant
                                updated.applyPreset(newValue)
                                settings.assistant = updated
                                saveSettings()
                                syncAssistant()
                            }
                        ),
                        tint: accentColor
                    )
                    Text(settings.assistant.preset.details(for: language))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(utilityText("Адрес API (OpenAI-совместимый)", "API base URL (OpenAI-compatible)"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        TextField("https://api.openai.com/v1", text: Binding(
                            get: { settings.assistant.baseURL },
                            set: { newValue in
                                settings.assistant.baseURL = newValue
                                saveSettings()
                            }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12))
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(utilityText("Модель", "Model"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        TextField(settings.assistant.preset.defaultModel.isEmpty ? "model" : settings.assistant.preset.defaultModel, text: Binding(
                            get: { settings.assistant.model },
                            set: { newValue in
                                settings.assistant.model = newValue
                                saveSettings()
                            }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12))
                        .frame(maxWidth: 220)
                    }
                }

                if settings.assistant.preset == .ollama {
                    HStack(spacing: 8) {
                        Text(utilityText("Модель без лимитов:", "Unlimited model:"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Button("smollm2:135m") { setOllamaModel("smollm2:135m") }
                            .buttonStyle(SoftPillButtonStyle())
                        Button("qwen2.5:0.5b") { setOllamaModel("qwen2.5:0.5b") }
                            .buttonStyle(SoftPillButtonStyle())
                        Spacer(minLength: 0)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Text(utilityText(
                        "smollm2:135m — самая лёгкая модель (~270 МБ), для простых вопросов; в русском тексте может ошибаться. qwen2.5:0.5b (~400 МБ) чуть умнее и лучше знает русский. Установка: ollama pull smollm2:135m. Запросы локальные, бесплатные и без лимитов.",
                        "smollm2:135m is the lightest model (~270 MB) for basic questions; its Russian can be shaky. qwen2.5:0.5b (~400 MB) is a bit smarter and better at Russian. Install with: ollama pull smollm2:135m. Requests are local, free and unlimited."
                    ))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(utilityText("API-ключ (хранится в связке ключей macOS)", "API key (stored in the macOS Keychain)"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        SecureField(utilityText("Ключ провайдера", "Provider key"), text: $assistantKeyDraft)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12))
                            .onSubmit { saveAssistantKey() }
                        Button(utilityText("Сохранить", "Save")) {
                            saveAssistantKey()
                        }
                        .buttonStyle(SoftPillButtonStyle())
                        .disabled(assistantKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines) == assistant.apiKey)
                        if assistant.hasAPIKey {
                            Button(utilityText("Удалить", "Remove"), role: .destructive) {
                                assistant.saveAPIKey("")
                                assistantKeyDraft = ""
                            }
                            .buttonStyle(SoftPillButtonStyle())
                        }
                    }
                    Text(assistant.hasAPIKey
                         ? utilityText("Ключ сохранён в связке ключей и не попадает в резервную копию.", "The key is saved in the Keychain and is not included in backups.")
                         : utilityText("Для OpenAI ключ обязателен. Для локального Ollama и своего сервера можно оставить пустым.", "OpenAI requires a key. Local Ollama and a custom server can work without one."))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 10) {
                    Button(utilityText("Проверить связь", "Test connection")) {
                        syncAssistant()
                        assistant.testConnection()
                    }
                    .buttonStyle(SoftPillButtonStyle())
                    .disabled(assistant.isTesting || assistant.isStreaming)
                    if assistant.isTesting {
                        ProgressView().controlSize(.small)
                    }
                    if let status = assistant.statusMessage {
                        Text(status)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(assistant.statusIsError ? SpogTheme.danger : Color.secondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }

                Divider()

                Toggle(utilityText("Прикладывать задачи и заметки", "Attach tasks and notes"), isOn: Binding(
                    get: { settings.assistant.includeContext },
                    set: { newValue in
                        var updated = settings.assistant
                        updated.includeContext = newValue
                        settings.assistant = updated
                        saveSettings()
                        syncAssistant()
                    }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)
                Text(utilityText(
                    "Если включено, к сообщению добавляются ближайшие задачи, последние заметки и статус фокуса. По умолчанию выключено.",
                    "When on, upcoming tasks, recent notes and focus status are attached to your message. Off by default."
                ))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

                Toggle(utilityText("Искать в интернете", "Search the web"), isOn: Binding(
                    get: { settings.assistant.webSearchEnabled },
                    set: { newValue in
                        var updated = settings.assistant
                        updated.webSearchEnabled = newValue
                        settings.assistant = updated
                        saveSettings()
                        syncAssistant()
                    }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)
                Text(utilityText(
                    "Перед ответом вопрос ищется в бесплатных Wikipedia и DuckDuckGo (без ключа и регистрации). Запрос уходит этим сервисам, а найденные фрагменты — выбранному провайдеру. По умолчанию выключено; если результатов нет, помощник отвечает без них.",
                    "Before answering, the question is looked up on free Wikipedia and DuckDuckGo (no key or sign-up). The query goes to those services and the snippets go to your chosen provider. Off by default; if nothing is found, the assistant answers without results."
                ))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

                Toggle(utilityText("Плавающий шарик помощника", "Floating assistant orb"), isOn: Binding(
                    get: { settings.assistant.showOrb },
                    set: { newValue in
                        var updated = settings.assistant
                        updated.showOrb = newValue
                        settings.assistant = updated
                        saveSettings()
                        syncAssistant()
                    }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)
                Text(utilityText(
                    "Небольшой шарик поверх окон: нажми, чтобы открыть помощника, или перетащи его в удобное место.",
                    "A small orb above windows: click to open the assistant or drag it wherever it suits you."
                ))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    Button(utilityText("Очистить историю чата", "Clear chat history")) {
                        assistant.clear()
                    }
                    .buttonStyle(SoftPillButtonStyle())
                    .disabled(assistant.history.isEmpty || assistant.isStreaming)
                    if assistant.isStreaming {
                        Button(utilityText("Остановить ответ", "Stop reply")) {
                            assistant.stop()
                        }
                        .buttonStyle(SoftPillButtonStyle())
                    }
                    Spacer(minLength: 0)
                }
                Text(utilityText(
                    "История чата хранится локально в assistant.json и удаляется вместе со всеми данными. Приложение не отправляет ничего без твоего действия.",
                    "Chat history is stored locally in assistant.json and removed with all data. The app sends nothing without your action."
                ))
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
            }
        }
        .animation(listAnimation, value: settings.assistant)
    }

    private func saveAssistantKey() {
        assistant.saveAPIKey(assistantKeyDraft)
        assistantKeyDraft = assistant.apiKey
    }

    private var appScaleSetting: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 12) {
                appScaleCaption
                    .frame(maxWidth: 420, alignment: .leading)
                Spacer(minLength: 12)
                appScalePicker
            }
            VStack(alignment: .leading, spacing: 8) {
                appScaleCaption
                appScalePicker
            }
        }
    }

    private var appScaleCaption: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(utilityText("Масштаб приложения", "App scale"))
                .font(.system(size: 12.5, weight: .medium))
            Text(utilityText(
                "Размер всего интерфейса: панелей, текста и отступов. Меняется также клавишами ⌘+ и ⌘−, сброс — ⌘0.",
                "Size of the whole interface: panels, text and spacing. Also changed with ⌘+ and ⌘−, reset with ⌘0."
            ))
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var appScalePicker: some View {
        PillSegmentedControl(
            options: AppScale.allCases.map { scale in
                PillSegment(value: scale, title: scale.displayTitle)
            },
            selection: Binding(
                get: { settings.appScale },
                set: { setAppScale($0) }
            ),
            tint: accentColor
        )
        .fixedSize()
    }

    private func setOllamaModel(_ name: String) {
        guard settings.assistant.model != name else { return }
        settings.assistant.model = name
        saveSettings()
        syncAssistant()
    }

    private func setAppScale(_ scale: AppScale) {
        guard settings.appScale != scale else { return }
        settings.appScale = scale
        saveSettings()
    }

    private func saveSettings() {
        notch.setSettings(settings.notch)
        syncNotchData()
        syncAssistant()
        do {
            try AppSettingsStore.save(settings, to: settingsURL)
            settingsIsError = false
            settingsMessage = nil
        } catch {
            settingsIsError = true
            settingsMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func openDataFolder() {
        if !FileManager.default.fileExists(atPath: dataDirectory.path) {
            try? FileManager.default.createDirectory(at: dataDirectory, withIntermediateDirectories: true)
        }
        NSWorkspace.shared.activateFileViewerSelecting([dataDirectory])
    }

    private func exportPlanner() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "spog-planner.json"
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try SemesterPlannerStore.save(planner, to: url)
            settingsIsError = false
            settingsMessage = strings.settingsExported
        } catch {
            settingsIsError = true
            settingsMessage = strings.settingsExportFailed(error.localizedDescription)
        }
    }

    private func exportUtilityFile<T: Encodable>(_ value: T, name: String) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = name
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            try encoder.encode(value).write(to: url, options: .atomic)
            settingsIsError = false
            settingsMessage = utilityText("Экспорт завершён.", "Export complete.")
        } catch {
            settingsIsError = true
            settingsMessage = strings.settingsExportFailed(error.localizedDescription)
        }
    }

    private func readUtilityFile<T: Decodable>(_ type: T.Type) -> T? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        do {
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= 10_000_000 else {
                settingsIsError = true
                settingsMessage = utilityText("Файл больше 10 МБ.", "File exceeds 10 MB.")
                return nil
            }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(type, from: Data(contentsOf: url))
        } catch {
            settingsIsError = true
            settingsMessage = strings.settingsImportFailed(error.localizedDescription)
            return nil
        }
    }

    private func importNotes(_ incoming: NotesCollection) {
        let merged = notes.merged(with: incoming)
        do {
            try NotesStore.save(merged, to: notesURL)
            notes = merged
            if selectedNoteID == nil { selectedNoteID = notes.notes.first?.id }
            loadSelectedNote(selectedNoteID)
            settingsIsError = false
            settingsMessage = utilityText("Заметки объединены.", "Notes merged.")
        } catch {
            settingsIsError = true
            settingsMessage = strings.settingsImportFailed(error.localizedDescription)
        }
    }

    private func importSchedule(_ incoming: ClassSchedule) {
        do {
            var validated = ClassSchedule()
            for meeting in incoming.meetings { try validated.addValidated(meeting) }
            try ScheduleStore.save(validated, to: scheduleURL)
            schedule = validated
            settingsIsError = false
            settingsMessage = utilityText("Расписание импортировано.", "Schedule imported.")
        } catch {
            settingsIsError = true
            settingsMessage = strings.settingsImportFailed(error.localizedDescription)
        }
    }

    private func exportBackup() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = SpogBackupStore.suggestedFileName()
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let backup = SpogBackup(planner: planner, schedule: schedule, notes: notes, work: work, focusHistory: focusHistory)
            try SpogBackupStore.write(backup, to: url)
            settingsIsError = false
            settingsMessage = strings.settingsExportedBackup
        } catch {
            settingsIsError = true
            settingsMessage = strings.settingsExportFailed(error.localizedDescription)
        }
    }

    private func chooseImportBackup() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let backup = try SpogBackupStore.read(from: url)
            pendingImportBackup = backup
        } catch {
            settingsIsError = true
            settingsMessage = strings.settingsImportFailed(error.localizedDescription)
        }
    }

    private func importBackup(_ backup: SpogBackup) {
        guard canSaveToStorage else {
            settingsIsError = true
            settingsMessage = strings.saveBlockedError
            return
        }
        let mergedNotes = notes.merged(with: backup.notes)
        do {
            try NotesStore.save(mergedNotes, to: notesURL)
        } catch {
            settingsIsError = true
            settingsMessage = strings.settingsImportFailed(error.localizedDescription)
            return
        }
        notes = mergedNotes
        if selectedNoteID == nil {
            selectedNoteID = notes.notes.first?.id
        }
        loadSelectedNote(selectedNoteID)
        planner = backup.planner
        schedule = backup.schedule
        selectedFilter = .next7
        plannerSearch = ""
        savePlanner()
        saveSchedule()
        work = backup.work
        saveWork()
        if let selected = selectedWorkItemID, work.items.contains(where: { $0.id == selected }) {
            // Keep the current selection when the imported library still has it.
        } else {
            selectedWorkItemID = work.items.first?.id
        }
        let mergedHistory = focusHistory.merged(with: backup.focusHistory)
        focusHistory = mergedHistory
        completedFocusSessions = max(completedFocusSessions, mergedHistory.totalSessions)
        UserDefaults.standard.set(completedFocusSessions, forKey: "spog.completedFocusSessions")
        saveFocusHistory()
        settingsIsError = false
        settingsMessage = strings.settingsImported(tasks: planner.tasks.count, classes: schedule.meetings.count)
    }

    private func saveTeachers(_ updated: TeacherJournal) -> String? {
        do {
            try TeacherStore.save(updated, to: teachersURL)
            return nil
        } catch {
            return strings.genericError(error.localizedDescription)
        }
    }

    private func deleteAllData() {
        let manager = FileManager.default
        do {
            for url in [plannerURL, notesURL, materialsURL, settingsURL, scheduleURL, workURL, displaysURL, focusHistoryURL, teachersURL, dataDirectory.appendingPathComponent("atmosphere.json"), dataDirectory.appendingPathComponent("assistant.json")] {
                if manager.fileExists(atPath: url.path) {
                    try manager.removeItem(at: url)
                }
            }
            planner = SemesterPlanner(semesterName: strings.defaultSemester)
            teacherJournal = TeacherJournal()
            schedule = ClassSchedule()
            resetClassForm()
            scheduleMessage = nil
            notes = NotesCollection()
            clipboard.enable(false)
            atmosphere.reset()
            radio.reset()
            quickNoteText = ""
            quickNoteMessage = nil
            showDailyQuote = true
            materials = MaterialsLibrary()
            work = WorkLibrary()
            displayPresets = DisplayPresetLibrary()
            displayPresetName = ""
            displayMessage = nil
            settings = AppSettings()
            notch.setSettings(settings.notch)
            syncNotchData()
            assistant.resetAll()
            assistantKeyDraft = ""
            syncAssistant()
            mirror.resetCamera()
            syncMirror()
            language = AppLanguage.current
            sidebarWidth = settings.layout.sidebarWidth
            sidebarPosition = settings.layout.sidebarPosition
            focusSession = FocusSession(settings: settings.focus)
            breakReminder = BreakReminder(settings: settings.breakReminder)
            warmUpReminder = WarmUpReminder(settings: settings.warmUp)
            completedFocusSessions = 0
            focusHistory = FocusHistory()
            UserDefaults.standard.removeObject(forKey: "spog.completedFocusSessions")
            selectedSection = .home
            selectedNoteID = nil
            noteTitle = ""
            noteBody = ""
            selectedMaterialID = nil
            materialEntries = []
            plannerMessage = nil
            plannerIsError = false
            noteMessage = nil
            materialMessage = nil
            settingsIsError = false
            settingsMessage = strings.settingsDeleted
        } catch {
            settingsIsError = true
            settingsMessage = strings.settingsDeleteFailed(error.localizedDescription)
        }
    }

    // MARK: - Planner actions

    private func addTask() {
        let task = StudyTask(course: course, title: title, kind: kind, dueDate: dueDate)
        do {
            try planner.addTaskValidated(task)
            withAnimation(listAnimation) {
                plannerIsError = false
                plannerMessage = strings.addedMessage(course: task.course, title: task.title)
                title = ""
                savePlanner()
            }
        } catch AddTaskError.emptyCourse {
            plannerIsError = true
            plannerMessage = strings.emptyCourseError
        } catch AddTaskError.emptyTitle {
            plannerIsError = true
            plannerMessage = strings.emptyTitleError
        } catch AddTaskError.duplicate {
            plannerIsError = true
            plannerMessage = strings.duplicateError
        } catch {
            plannerIsError = true
            plannerMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func updateTask(_ task: StudyTask) {
        do {
            try planner.updateTaskValidated(task)
            withAnimation(listAnimation) {
                plannerIsError = false
                plannerMessage = strings.updatedMessage(course: task.course, title: task.title)
                savePlanner()
            }
        } catch AddTaskError.emptyCourse {
            plannerIsError = true
            plannerMessage = strings.emptyCourseError
        } catch AddTaskError.emptyTitle {
            plannerIsError = true
            plannerMessage = strings.emptyTitleError
        } catch AddTaskError.duplicate {
            plannerIsError = true
            plannerMessage = strings.duplicateError
        } catch AddTaskError.notFound {
            plannerIsError = true
            plannerMessage = strings.notFoundError
        } catch {
            plannerIsError = true
            plannerMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func deleteTask(_ task: StudyTask) {
        guard planner.removeTask(taskID: task.id) else {
            plannerIsError = true
            plannerMessage = strings.notFoundError
            return
        }
        withAnimation(listAnimation) {
            plannerIsError = false
            plannerMessage = strings.deletedMessage(course: task.course, title: task.title)
            savePlanner()
        }
    }

    private func savePlanner() {
        guard canSaveToStorage else {
            plannerIsError = true
            plannerMessage = strings.saveBlockedError
            return
        }
        do {
            try SemesterPlannerStore.save(planner, to: plannerURL)
        } catch {
            plannerIsError = true
            plannerMessage = strings.saveFailedError(error.localizedDescription)
        }
    }
}

// MARK: - Task row

private struct TaskRow: View {
    let task: StudyTask
    let language: AppLanguage
    let strings: PlannerStrings
    let canEdit: Bool
    let accent: Color
    let now: Date
    let onStatusChange: (TaskStatus) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    @State private var isHovering = false

    private var isDone: Bool { task.status == .done }

    var body: some View {
        let phrase = duePhrase(for: task.dueDate, now: now, strings: strings)
        HStack(alignment: .center, spacing: 12) {
            Button {
                onStatusChange(isDone ? .pending : .done)
            } label: {
                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(isDone ? SpogTheme.positive : Color.secondary.opacity(isHovering ? 0.9 : 0.55))
            }
            .buttonStyle(.plain)
            .disabled(!canEdit)
            .help(isDone ? task.status.displayTitle(for: language) : strings.focusMarkDone)

            IconTile(systemImage: task.kind.iconName, tint: task.kind.tint, size: 34, cornerRadius: 10)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(task.course)
                        .font(.system(size: 14, weight: .semibold))
                        .strikethrough(isDone, color: .secondary)
                        .foregroundStyle(isDone ? .secondary : .primary)
                        .lineLimit(1)
                    TagChip(
                        text: task.kind.displayTitle(for: language),
                        color: task.kind.tint
                    )
                }
                Text(task.title)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .strikethrough(isDone, color: .secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if !isDone {
                TagChip(
                    text: phrase.text,
                    systemImage: task.status == .inProgress ? "circle.lefthalf.filled" : (task.dueDate < now ? "exclamationmark" : "clock"),
                    color: phrase.color
                )
            } else {
                TagChip(text: strings.dueDone, systemImage: "checkmark", color: SpogTheme.positive)
            }

            Text(SpogFormat.dateTime(task.dueDate))
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Menu {
                ForEach(TaskStatus.allCases, id: \.self) { status in
                    Button {
                        onStatusChange(status)
                    } label: {
                        Label(status.displayTitle(for: language), systemImage: status.iconName)
                    }
                }
            } label: {
                Label(task.status.displayTitle(for: language), systemImage: task.status.iconName)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(task.status.tint)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .disabled(!canEdit)
            .opacity(canEdit ? 1 : 0.4)

            HStack(spacing: 2) {
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.borderless)
                .help(strings.editButton)

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.borderless)
                .help(strings.deleteButton)
            }
            .foregroundStyle(.secondary)
            .disabled(!canEdit)
            .opacity(canEdit ? (isHovering ? 1 : 0) : 0.25)
            .animation(.easeInOut(duration: 0.15), value: isHovering)
        }
        .padding(.vertical, 11)
        .padding(.horizontal, 14)
        .glassCardBackground(isHovering: isHovering, isDone: isDone, accent: accent)
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onHover { hovering in
            isHovering = hovering
        }
        .contextMenu {
            Button(action: onEdit) {
                Label(strings.editButton, systemImage: "pencil")
            }
            Button(role: .destructive, action: onDelete) {
                Label(strings.deleteButton, systemImage: "trash")
            }
        }
    }
}

private extension View {
    func glassCardBackground(isHovering: Bool, isDone: Bool, accent: Color) -> some View {
        modifier(TaskCardBackgroundModifier(isHovering: isHovering, isDone: isDone, accent: accent))
    }
}

private struct TaskCardBackgroundModifier: ViewModifier {
    let isHovering: Bool
    let isDone: Bool
    let accent: Color
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.035) : Color.black.opacity(0.025))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        isHovering ? Color.primary.opacity(0.22) : Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.07),
                        lineWidth: 0.75
                    )
            }
            .opacity(isDone ? 0.55 : 1)
    }
}

// MARK: - Edit sheet

private struct EditTaskSheet: View {
    let task: StudyTask
    let language: AppLanguage
    let strings: PlannerStrings
    let onSave: (StudyTask) -> Void
    let onCancel: () -> Void

    @State private var course: String
    @State private var title: String
    @State private var kind: AssessmentKind
    @State private var dueDate: Date

    init(
        task: StudyTask,
        language: AppLanguage,
        strings: PlannerStrings,
        onSave: @escaping (StudyTask) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.task = task
        self.language = language
        self.strings = strings
        self.onSave = onSave
        self.onCancel = onCancel
        _course = State(initialValue: task.course)
        _title = State(initialValue: task.title)
        _kind = State(initialValue: task.kind)
        _dueDate = State(initialValue: task.dueDate)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(strings.editButton)
                .font(.title3.weight(.semibold))

            VStack(alignment: .leading, spacing: 4) {
                Text(strings.courseField)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(strings.coursePlaceholder, text: $course)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(strings.taskField)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(strings.taskPlaceholder, text: $title)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(strings.typePicker)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker(strings.typePicker, selection: $kind) {
                    ForEach(AssessmentKind.allCases, id: \.self) { item in
                        Text(item.displayTitle(for: language)).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(strings.dueLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                DatePicker(strings.dueLabel, selection: $dueDate, displayedComponents: [.date, .hourAndMinute])
                    .labelsHidden()
                    .datePickerStyle(.field)
            }

            HStack(spacing: 10) {
                Spacer()
                Button(strings.cancelButton, action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button(action: save) {
                    Text(strings.saveButton)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 420)
    }

    private func save() {
        onSave(
            StudyTask(
                id: task.id,
                course: course,
                title: title,
                kind: kind,
                dueDate: dueDate,
                status: task.status
            )
        )
    }
}

// MARK: - Shortcut editor

private struct ShortcutEditor: View {
    let strings: PlannerStrings
    let current: ShortcutBinding?
    let onCommit: (ShortcutBinding?) -> Void

    @State private var key: String
    @State private var modifiers: Set<ShortcutModifier>

    private static let availableKeys: [String] = {
        let letters = (UnicodeScalar("a").value...UnicodeScalar("z").value).compactMap { String(UnicodeScalar($0) ?? "a") }
        let digits = (0...9).map(String.init)
        return letters + digits + [",", ".", "/", "-", "=", "[", "]"]
    }()

    init(strings: PlannerStrings, current: ShortcutBinding?, onCommit: @escaping (ShortcutBinding?) -> Void) {
        self.strings = strings
        self.current = current
        self.onCommit = onCommit
        _key = State(initialValue: current?.key ?? "")
        _modifiers = State(initialValue: current?.modifiers ?? [.command])
    }

    private var preview: String {
        let binding = ShortcutBinding(key: key, modifiers: modifiers)
        return binding.isUsable ? binding.display : strings.settingsShortcutDisabled
    }

    var body: some View {
        HStack(spacing: 6) {
            Picker("", selection: $key) {
                Text(strings.settingsKeyDisabled).tag("")
                ForEach(Self.availableKeys, id: \.self) { item in
                    Text(item.uppercased()).tag(item)
                }
            }
            .labelsHidden()
            .frame(width: 76)

            ForEach(ShortcutModifier.allCases, id: \.self) { modifier in
                Button {
                    if modifiers.contains(modifier) {
                        modifiers.remove(modifier)
                    } else {
                        modifiers.insert(modifier)
                    }
                } label: {
                    Text(modifier.symbol)
                        .font(.system(size: 12, weight: .medium))
                        .frame(width: 22, height: 20)
                        .foregroundStyle(modifiers.contains(modifier) ? .primary : .secondary)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(Color.primary.opacity(modifiers.contains(modifier) ? 0.12 : 0.04))
                        )
                }
                .buttonStyle(.plain)
                .help(modifier.symbol)
            }

            Text(preview)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .frame(width: 62, alignment: .leading)
        }
        .onChange(of: key) { _ in commit() }
        .onChange(of: modifiers) { _ in commit() }
    }

    private func commit() {
        let binding = ShortcutBinding(key: key, modifiers: modifiers)
        guard binding.isUsable else {
            onCommit(nil)
            return
        }
        guard binding != current else { return }
        onCommit(binding)
    }
}

// MARK: - Rename material sheet

private struct RenameMaterialSheet: View {
    let strings: PlannerStrings
    @Binding var name: String
    let onSave: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(strings.materialsRenameTitle)
                .font(.title3.weight(.semibold))
            Text(strings.materialsNameField)
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField(strings.materialsNamePlaceholder, text: $name)
                .textFieldStyle(.roundedBorder)
                .onSubmit(onSave)
            HStack {
                Spacer()
                Button(strings.cancelButton, action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button(strings.saveButton, action: onSave)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 380)
    }
}

// MARK: - Model styling

private extension AssessmentKind {
    var iconName: String {
        switch self {
        case .exam: return "graduationcap.fill"
        case .test: return "checkmark.seal.fill"
        case .coursework: return "doc.text.fill"
        }
    }

    var tint: Color {
        Color.primary.opacity(0.82)
    }
}

private extension TaskStatus {
    var iconName: String {
        switch self {
        case .pending: return "clock"
        case .inProgress: return "bolt.fill"
        case .done: return "checkmark.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .pending: return .secondary
        case .inProgress: return .primary
        case .done: return SpogTheme.positive
        }
    }
}

private extension AppModule {
    var guideIconName: String {
        switch self {
        case .planner: return "graduationcap"
        case .focus: return "timer"
        case .notes: return "note.text"
        case .materials: return "folder"
        case .work: return "briefcase.fill"
        case .displays: return "display"
        }
    }
}

private extension AccentPalette {
    var color: Color {
        switch self {
        case .blue: return Color(red: 0.20, green: 0.52, blue: 0.96)
        case .violet: return Color(red: 0.49, green: 0.36, blue: 0.96)
        case .pink: return Color(red: 0.91, green: 0.32, blue: 0.55)
        case .orange: return Color(red: 0.96, green: 0.53, blue: 0.20)
        case .green: return Color(red: 0.20, green: 0.68, blue: 0.43)
        case .graphite: return Color(red: 0.42, green: 0.44, blue: 0.50)
        }
    }
}

private extension AppearanceMode {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

private extension MaterialCategory {
    var iconName: String {
        switch self {
        case .submission: return "tray.and.arrow.up.fill"
        case .theory: return "book.fill"
        case .other: return "folder.fill"
        }
    }

    func tint(accent: Color) -> Color {
        Color.primary.opacity(0.82)
    }
}

private struct MiniNavItem: Identifiable {
    let id: Int
    let section: AppSection
    let title: String
    let icon: String
}

private struct MenuBarMiniApp: View {
    @Binding var focusSession: FocusSession
    let focusTask: StudyTask?
    @Binding var countdown: CountdownTimer
    @Binding var breakReminder: BreakReminder
    @Binding var warmUp: WarmUpReminder
    let eyeRestEnabled: Bool
    @ObservedObject var atmosphere: AtmospherePlayer
    @ObservedObject var clipboard: ClipboardSession
    let upcomingTasks: [StudyTask]
    let notesCount: Int
    let language: AppLanguage
    let onCompleteTask: (UUID) -> Void
    let onQuickNote: (String) -> String?
    let onOpen: (AppSection) -> Void
    let onOpenFocusTab: (FocusTab) -> Void
    let onOpenWarmUpGuide: () -> Void
    let onToggleClipboard: (Bool) -> Void
    let onSetLanguage: (AppLanguage) -> Void

    @State private var quickNote = ""
    @State private var quickNoteStatus: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private func tr(_ ru: String, _ en: String) -> String {
        language == .ru ? ru : en
    }

    private func formattedTime(_ seconds: Int) -> String {
        let clamped = max(seconds, 0)
        return String(format: "%02d:%02d", clamped / 60, clamped % 60)
    }

    private func soundTitle(_ kind: SoundKind) -> String {
        switch kind {
        case .white: return tr("Белый шум", "White noise")
        case .pink: return tr("Розовый шум", "Pink noise")
        case .brown: return tr("Коричневый шум", "Brown noise")
        case .rain: return tr("Дождь", "Rain")
        case .ocean: return tr("Океан", "Ocean")
        case .wind: return tr("Ветер", "Wind")
        case .forest: return tr("Лес", "Forest")
        case .fire: return tr("Костёр", "Fireplace")
        case .stream: return tr("Ручей", "Stream")
        case .night: return tr("Ночь", "Night")
        case .cafe: return tr("Кафе", "Cafe")
        case .study: return tr("Учёба", "Study")
        case .coding: return tr("Кодинг", "Coding")
        case .work: return tr("Работа", "Work")
        case .cleaning: return tr("Уборка", "Cleaning")
        case .piano: return tr("Пианино", "Piano")
        }
    }

    private func soundIcon(_ kind: SoundKind) -> String {
        switch kind {
        case .rain: return "cloud.rain.fill"
        case .ocean: return "water.waves"
        case .fire: return "flame.fill"
        case .forest: return "leaf.fill"
        case .cafe: return "cup.and.saucer.fill"
        case .study: return "book.fill"
        case .coding: return "chevron.left.forwardslash.chevron.right"
        case .work: return "briefcase.fill"
        case .cleaning: return "sparkles"
        case .piano: return "pianokeys"
        case .night: return "moon.stars.fill"
        case .wind: return "wind"
        case .stream: return "drop.fill"
        default: return "waveform"
        }
    }

    private let quickSounds: [SoundKind] = [.rain, .ocean, .fire, .study, .coding, .work, .cleaning, .night]

    private var navItems: [MiniNavItem] {
        [
            MiniNavItem(id: 0, section: .home, title: tr("Главная", "Home"), icon: "house.fill"),
            MiniNavItem(id: 1, section: .planner, title: tr("Планер", "Planner"), icon: "checklist"),
            MiniNavItem(id: 2, section: .focus, title: tr("Фокус", "Focus"), icon: "timer"),
            MiniNavItem(id: 3, section: .notes, title: tr("Заметки", "Notes"), icon: "note.text"),
            MiniNavItem(id: 4, section: .materials, title: tr("Материалы", "Materials"), icon: "folder.fill"),
            MiniNavItem(id: 5, section: .work, title: tr("Работа", "Work"), icon: "briefcase.fill"),
            MiniNavItem(id: 6, section: .displays, title: tr("Дисплеи", "Displays"), icon: "display"),
            MiniNavItem(id: 7, section: .clipboard, title: tr("Буфер", "Clipboard"), icon: "doc.on.clipboard"),
            MiniNavItem(id: 8, section: .atmosphere, title: tr("Атмосфера", "Atmosphere"), icon: "waveform"),
            MiniNavItem(id: 11, section: .radio, title: tr("Радио", "Radio"), icon: "dot.radiowaves.left.and.right"),
            MiniNavItem(id: 9, section: .settings, title: tr("Настройки", "Settings"), icon: "gearshape.fill"),
            MiniNavItem(id: 10, section: .guide, title: tr("Справка", "Help"), icon: "questionmark.circle"),
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                focusPanel
                if warmUp.settings.isEnabled && warmUp.isDue {
                    warmUpPanel
                }
                if eyeRestEnabled && breakReminder.isDue {
                    eyeRestPanel
                }
                tasksPanel
                quickNotePanel
                atmospherePanel
                clipboardPanel
                navigationPanel
            }
            .padding(14)
        }
        .frame(width: 372, height: 610)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.4))
    }

    private var header: some View {
        HStack(spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(0.92))
                Text("S")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color(nsColor: .windowBackgroundColor))
            }
            .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 0) {
                Text("Spog")
                    .font(.system(size: 15, weight: .bold))
                Text(Date().formatted(date: .abbreviated, time: .omitted))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                onSetLanguage(language == .ru ? .en : .ru)
            } label: {
                Text(language == .ru ? "RU" : "EN")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.065), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .help(tr("Переключить язык", "Switch language"))
            Button {
                onOpen(.settings)
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(tr("Настройки", "Settings"))
        }
    }

    private func panel<Content: View>(_ title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Color.primary)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            content()
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color(nsColor: .separatorColor).opacity(0.5), lineWidth: 0.75)
        )
    }

    private func roundIconButton(_ icon: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 27, height: 27)
                .background(Color.primary.opacity(0.07), in: Circle())
        }
        .buttonStyle(PressScaleButtonStyle(scale: 0.9))
        .help(help)
    }

    private var focusPanel: some View {
        panel(tr("Фокус", "Focus"), icon: "timer") {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .stroke(Color.primary.opacity(0.08), lineWidth: 4)
                    Circle()
                        .trim(from: 0, to: max(focusSession.progress, 0.004))
                        .stroke(Color.primary, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(reduceMotion ? nil : .linear(duration: 0.25), value: focusSession.progress)
                    Button {
                        if focusSession.isRunning {
                            focusSession.pause()
                        } else {
                            focusSession.start()
                        }
                    } label: {
                        Image(systemName: focusSession.isRunning ? "pause.fill" : "play.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color.primary)
                            .frame(width: 40, height: 40)
                            .contentShape(Circle())
                    }
                    .buttonStyle(PressScaleButtonStyle(scale: 0.9))
                    .help(focusSession.isRunning ? tr("Пауза", "Pause") : tr("Старт", "Start"))
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 2) {
                    Text(formattedTime(focusSession.remainingSeconds))
                        .font(.system(size: 22, weight: .bold).monospacedDigit())
                    Text(focusSession.isRunning || focusSession.remainingSeconds < focusSession.settings.workMinutes * 60
                        ? "\(focusSession.phase.displayTitle(for: language)) · \(focusTask.map { "\($0.course) — \($0.title)" } ?? tr("Без задачи", "No task"))"
                        : tr("Готов к работе", "Ready to focus"))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                HStack(spacing: 5) {
                    roundIconButton("arrow.counterclockwise", help: tr("Сброс", "Reset")) {
                        focusSession.reset()
                    }
                    roundIconButton("forward.end.fill", help: tr("Пропустить", "Skip")) {
                        focusSession.skip()
                    }
                    roundIconButton("hourglass", help: tr("Таймер", "Timer")) {
                        onOpenFocusTab(.timer)
                    }
                }
            }
            if countdown.isRunning || countdown.remainingSeconds < countdown.totalSeconds {
                Divider().opacity(0.6)
                HStack(spacing: 8) {
                    Image(systemName: "hourglass")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text("\(tr("Таймер", "Timer")) · \(formattedTime(countdown.remainingSeconds))")
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                    Spacer()
                    roundIconButton(countdown.isRunning ? "pause.fill" : "play.fill", help: countdown.isRunning ? tr("Пауза", "Pause") : tr("Старт", "Start")) {
                        if countdown.isRunning { countdown.pause() } else { countdown.start() }
                    }
                    roundIconButton("arrow.counterclockwise", help: tr("Сброс", "Reset")) {
                        countdown.reset()
                    }
                }
            }
        }
    }

    private var warmUpPanel: some View {
        panel(tr("Разминка и зарядка для глаз", "Warm-up & eye break"), icon: "figure.cooldown") {
            Text(tr("Пора размяться: короткая зарядка для глаз и тела.", "Time for a short eye and body warm-up."))
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
            HStack(spacing: 7) {
                Button {
                    onOpenWarmUpGuide()
                } label: {
                    Label(tr("Начать", "Start"), systemImage: "play.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .buttonStyle(SoftPillButtonStyle())
                Button {
                    warmUp.snooze()
                } label: {
                    Label(tr("Отложить", "Snooze"), systemImage: "clock.arrow.circlepath")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .buttonStyle(SoftPillButtonStyle())
                Spacer()
                roundIconButton("checkmark", help: tr("Готово", "Done")) {
                    warmUp.dismiss()
                }
            }
        }
    }

    private var eyeRestPanel: some View {
        panel(tr("Отдых для глаз", "Eye rest"), icon: "eye.fill") {
            Text(tr("Пора сделать короткую паузу и посмотреть вдаль.", "Time for a short break and a look into the distance."))
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
            HStack(spacing: 7) {
                Button {
                    breakReminder.dismiss()
                } label: {
                    Label(tr("Готово", "Done"), systemImage: "checkmark")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .buttonStyle(SoftPillButtonStyle())
                Button {
                    breakReminder.snooze()
                } label: {
                    Label(tr("Отложить", "Snooze"), systemImage: "clock.arrow.circlepath")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .buttonStyle(SoftPillButtonStyle())
                Spacer()
            }
        }
    }

    private var tasksPanel: some View {
        panel(tr("Задачи", "Tasks"), icon: "checklist") {
            if upcomingTasks.isEmpty {
                Text(tr("Нет активных задач — можно выдохнуть.", "No active tasks — take a breath."))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(upcomingTasks) { task in
                        HStack(spacing: 8) {
                            Button {
                                onCompleteTask(task.id)
                            } label: {
                                Image(systemName: "circle")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(task.kind.tint)
                                    .frame(width: 20, height: 20)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(PressScaleButtonStyle(scale: 0.86))
                            .help(tr("Отметить выполненной", "Mark as done"))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(task.title)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .lineLimit(1)
                                Text("\(task.course) · \(SpogFormat.dateTime(task.dueDate))")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            Text(task.kind.displayTitle(for: language))
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(task.kind.tint)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(task.kind.tint.opacity(0.12), in: Capsule())
                        }
                    }
                }
            }
            if upcomingTasks.count > 0 {
                Button {
                    onOpen(.planner)
                } label: {
                    Text(tr("Открыть планер", "Open planner"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.primary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var quickNotePanel: some View {
        panel(tr("Быстрая заметка", "Quick note"), icon: "square.and.pencil") {
            HStack(spacing: 6) {
                TextField(tr("Новая заметка…", "New note…"), text: $quickNote)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .onSubmit {
                        saveMiniNote()
                    }
                Button {
                    saveMiniNote()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(Color(nsColor: .windowBackgroundColor))
                        .frame(width: 26, height: 26)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.primary.opacity(quickNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.28 : 0.92))
                        )
                }
                .buttonStyle(PressScaleButtonStyle(scale: 0.9))
                .disabled(quickNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            if let quickNoteStatus {
                Text(quickNoteStatus)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            } else if notesCount > 0 {
                Text(tr("Заметок: \(notesCount)", "Notes: \(notesCount)"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private func saveMiniNote() {
        let body = quickNote.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return }
        if let error = onQuickNote(body) {
            quickNoteStatus = error
        } else {
            quickNote = ""
            quickNoteStatus = tr("Сохранено", "Saved")
        }
    }

    private var atmospherePanel: some View {
        panel(tr("Атмосфера", "Atmosphere"), icon: "waveform") {
            HStack(spacing: 8) {
                Image(systemName: soundIcon(atmosphere.kind))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 1) {
                    Text(soundTitle(atmosphere.kind))
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(atmosphere.isLoading
                        ? tr("Готовим звук…", "Preparing…")
                        : (atmosphere.playing ? tr("Играет", "Playing") : tr("Выключено", "Off")))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                Slider(value: $atmosphere.volume, in: 0...1)
                    .frame(width: 62)
                    .controlSize(.mini)
                roundIconButton(atmosphere.playing || atmosphere.isLoading ? "pause.fill" : "play.fill", help: atmosphere.playing ? tr("Остановить", "Stop") : tr("Играть", "Play")) {
                    atmosphere.toggle()
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    ForEach(quickSounds, id: \.self) { kind in
                        let selected = atmosphere.kind == kind
                        Button {
                            atmosphere.select(kind: kind)
                            if !(atmosphere.playing || atmosphere.isLoading) { atmosphere.play() }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: soundIcon(kind))
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text(soundTitle(kind))
                                    .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                            }
                            .foregroundStyle(selected ? Color.primary : Color.secondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(selected ? Color.primary.opacity(0.14) : Color.primary.opacity(0.05))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var clipboardPanel: some View {
        panel(tr("Буфер обмена", "Clipboard"), icon: "doc.on.clipboard") {
            HStack(spacing: 8) {
                Circle()
                    .fill(clipboard.enabled ? (clipboard.paused ? Color.secondary : SpogTheme.positive) : Color.secondary.opacity(0.4))
                    .frame(width: 6, height: 6)
                Text(
                    clipboard.enabled
                        ? (clipboard.paused ? tr("На паузе", "Paused") : tr("Активен · \(clipboard.history.items.count)", "Active · \(clipboard.history.items.count)"))
                        : tr("Выключен", "Off")
                )
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                Spacer()
                if clipboard.enabled, let latest = clipboard.history.items.first {
                    Button {
                        clipboard.copy(latest.text)
                    } label: {
                        Label(tr("Копировать", "Copy"), systemImage: "doc.on.doc")
                            .font(.system(size: 10.5, weight: .semibold))
                    }
                    .buttonStyle(SoftPillButtonStyle())
                    .help(latest.preview)
                }
                Toggle("", isOn: Binding(
                    get: { clipboard.enabled },
                    set: { onToggleClipboard($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
            }
        }
    }

    private var navigationPanel: some View {
        panel(tr("Все разделы", "All sections"), icon: "square.grid.2x2") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(navItems) { item in
                    Button {
                        onOpen(item.section)
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: item.icon)
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundStyle(Color.primary)
                                .frame(height: 18)
                            Text(item.title)
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .padding(.horizontal, 2)
                        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

#else
@main
struct SpogMacAppStub {
    static func main() {}
}
#endif

private struct HomeRowHeightKey: PreferenceKey {
    static var defaultValue: [String: CGFloat] = [:]
    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        for (key, height) in nextValue() {
            value[key] = max(value[key] ?? 0, height)
        }
    }
}
