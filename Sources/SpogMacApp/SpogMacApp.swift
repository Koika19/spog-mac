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

private enum AppSection: Hashable {
    case home
    case planner
    case focus
    case notes
    case materials
    case settings
    case guide
}

private enum PlannerTab: Hashable {
    case tasks
    case schedule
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
}

private struct MaterialEntry: Identifiable, Hashable {
    let url: URL
    let isDirectory: Bool
    var id: String { url.path }
    var name: String { url.lastPathComponent }
}

@main
struct SpogMacApp: App {
    @State private var planner: SemesterPlanner
    @State private var settings: AppSettings
    @State private var notes: NotesCollection
    @State private var materials: MaterialsLibrary
    @State private var focusSession: FocusSession
    @State private var completedFocusSessions: Int
    @State private var focusTaskID: UUID?
    @State private var focusMessage: String?
    @State private var selectedSection: AppSection = .home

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

    // Settings state
    @State private var settingsMessage: String?
    @State private var settingsIsError = false
    @State private var confirmDeleteAll = false
    @State private var pendingImportBackup: SpogBackup?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let canSaveToStorage: Bool
    private let language: AppLanguage
    private let strings: PlannerStrings
    private let dataDirectory: URL
    private let plannerURL: URL
    private let settingsURL: URL
    private let notesURL: URL
    private let materialsURL: URL
    private let scheduleURL: URL

    private var listAnimation: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.2)
    }

    init() {
        let language = AppLanguage.current
        let strings = PlannerStrings(language: language)
        self.language = language
        self.strings = strings

        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("SpogMac", isDirectory: true)
        self.dataDirectory = dir
        self.plannerURL = dir.appendingPathComponent("planner.json")
        self.settingsURL = dir.appendingPathComponent("settings.json")
        self.notesURL = dir.appendingPathComponent("notes.json")
        self.materialsURL = dir.appendingPathComponent("materials.json")
        self.scheduleURL = dir.appendingPathComponent("schedule.json")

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

        let loadedSettings = AppSettingsStore.load(from: dir.appendingPathComponent("settings.json"))
        _settings = State(initialValue: loadedSettings)
        _focusSession = State(initialValue: FocusSession(settings: loadedSettings.focus))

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

        _completedFocusSessions = State(initialValue: UserDefaults.standard.integer(forKey: "spog.completedFocusSessions"))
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

    private var accentColor: Color {
        settings.accentPalette.color
    }

    private var preferredScheme: ColorScheme? {
        settings.appearance.colorScheme
    }

    var body: some Scene {
        WindowGroup(strings.windowTitle) {
            NavigationSplitView {
                sidebar
                    .navigationSplitViewColumnWidth(min: 205, ideal: 220)
            } detail: {
                detail
            }
            .navigationSplitViewStyle(.balanced)
            .tint(accentColor)
            .preferredColorScheme(preferredScheme)
            .frame(minWidth: 920, minHeight: 600)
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
                tickFocusTimer()
            }
        }
        .defaultSize(width: 1080, height: 700)
        .defaultPosition(.center)
        .windowResizability(.contentMinSize)
        .commands {
            CommandMenu(strings.sectionMenu) {
                commandButton(.openHome, title: strings.moduleHome)
                commandButton(.openPlanner, title: strings.modulePlanner, module: .planner)
                commandButton(.openFocus, title: strings.moduleFocus, module: .focus)
                commandButton(.openNotes, title: strings.moduleNotes, module: .notes)
                commandButton(.openMaterials, title: strings.moduleMaterials, module: .materials)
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

    private var sidebar: some View {
        List(selection: $selectedSection) {
            Section(strings.windowTitle) {
                sidebarRow(.home, title: strings.moduleHome, icon: "house")
                if settings.isEnabled(.planner) {
                    sidebarRow(.planner, title: strings.modulePlanner, icon: "graduationcap")
                }
                if settings.isEnabled(.focus) {
                    sidebarRow(.focus, title: strings.moduleFocus, icon: "timer")
                }
                if settings.isEnabled(.notes) {
                    sidebarRow(.notes, title: strings.moduleNotes, icon: "note.text")
                }
                if settings.isEnabled(.materials) {
                    sidebarRow(.materials, title: strings.moduleMaterials, icon: "folder")
                }
            }

            Section {
                sidebarRow(.guide, title: strings.moduleGuide, icon: "questionmark.circle")
                sidebarRow(.settings, title: strings.moduleSettings, icon: "gearshape")
            }
        }
        .listStyle(.sidebar)
    }

    private func sidebarRow(_ section: AppSection, title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .tag(section)
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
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
        case .settings:
            settingsView
        case .guide:
            guideView
        }
    }

    private func moduleDisabledView(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "power")
                .font(.system(size: 28))
                .foregroundStyle(.tertiary)
            Text(message)
                .font(.headline)
            Button(strings.homeOpenSettings) {
                selectedSection = .settings
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func pageHeader(_ title: String, subtitle: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.title2.weight(.semibold))
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Home

    private var homeView: some View {
        let anyModuleEnabled = AppModule.allCases.contains { settings.isEnabled($0) }
        return ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(strings.homeGreeting)
                        .font(.largeTitle.weight(.semibold))
                    Text(strings.homeSubtitle)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                    Text(Date(), style: .date)
                        .font(.subheadline)
                        .foregroundStyle(.tertiary)
                }

                if !anyModuleEnabled {
                    VStack(spacing: 12) {
                        Image(systemName: "square.grid.2x2")
                            .font(.system(size: 28))
                            .foregroundStyle(.tertiary)
                        Text(strings.homeNoModulesTitle)
                            .font(.headline)
                        Text(strings.homeNoModulesSubtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button(strings.homeOpenSettings) {
                            selectedSection = .settings
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                } else {
                    if settings.isEnabled(.planner) {
                        todayPlanSection
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 16)], alignment: .leading, spacing: 16) {
                        if settings.isEnabled(.planner) {
                            plannerSummaryCard
                        }
                        if settings.isEnabled(.focus) {
                            focusSummaryCard
                        }
                        if settings.isEnabled(.notes) {
                            notesSummaryCard
                        }
                        if settings.isEnabled(.materials) {
                            materialsSummaryCard
                        }
                    }
                }
            }
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var todayPlanSection: some View {
        let now = Date()
        let todayTasks = planner.tasks(on: now)
        let todayClasses = schedule.meetings(on: now)
        let weekTasks = priorityTasks
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(strings.homeToday)
                    .font(.headline)
                Spacer()
                Button(strings.homeViewSchedule) {
                    plannerTab = .schedule
                    selectedSection = .planner
                }
                .buttonStyle(.link)
            }

            if todayTasks.isEmpty && todayClasses.isEmpty {
                Text(strings.homeNoToday)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                HStack(alignment: .top, spacing: 26) {
                    if !todayTasks.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(strings.homeTasksToday.uppercased())
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                            ForEach(todayTasks) { task in
                                HStack(spacing: 8) {
                                    Image(systemName: task.kind.iconName)
                                        .font(.caption)
                                        .foregroundStyle(task.kind.tint)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("\(task.course) — \(task.title)")
                                            .font(.subheadline)
                                            .lineLimit(1)
                                        Text(SpogFormat.dateTime(task.dueDate))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if !todayClasses.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(strings.homeClassesToday.uppercased())
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                            ForEach(todayClasses) { meeting in
                                HStack(spacing: 8) {
                                    Text(SpogFormat.time(meeting.startMinutes))
                                        .font(.subheadline.monospacedDigit().weight(.medium))
                                        .foregroundStyle(accentColor)
                                        .frame(width: 44, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(meeting.course)
                                            .font(.subheadline)
                                            .lineLimit(1)
                                        if !meeting.room.isEmpty {
                                            Text(meeting.room)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }

            Divider()

            Text(strings.homeWeek)
                .font(.subheadline.weight(.medium))

            if weekTasks.isEmpty {
                Text(strings.homeNoUpcoming)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(weekTasks.prefix(8)) { task in
                        HStack(spacing: 8) {
                            Image(systemName: task.kind.iconName)
                                .font(.caption)
                                .foregroundStyle(task.kind.tint)
                            Text("\(task.course) — \(task.title)")
                                .font(.subheadline)
                                .lineLimit(1)
                            Text(task.kind.displayTitle(for: language))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(SpogFormat.dateTime(task.dueDate))
                                .font(.caption)
                                .foregroundStyle(task.dueDate < Date() ? .red : .secondary)
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }

    private func summaryCard<Content: View>(
        title: String,
        icon: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundStyle(accentColor)
                Text(title)
                    .font(.headline)
                Spacer()
            }
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }

    private var plannerSummaryCard: some View {
        summaryCard(title: strings.modulePlanner, icon: "graduationcap") {
            if priorityTasks.isEmpty {
                Text(strings.homeNoUpcoming)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(priorityTasks.prefix(3)) { task in
                        HStack(spacing: 6) {
                            Image(systemName: task.kind.iconName)
                                .font(.caption)
                                .foregroundStyle(task.kind.tint)
                            Text("\(task.course) — \(task.title)")
                                .font(.subheadline)
                                .lineLimit(1)
                            Spacer()
                            Text(task.dueDate, style: .date)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            HStack(spacing: 8) {
                Text("\(doneCount) / \(planner.tasks.count) · \(Int((progress * 100).rounded()))%")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                if overdueCount > 0 {
                    Text(strings.homeOverdue(overdueCount))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.red)
                }
                Spacer()
                Button(strings.homeOpenPlanner) {
                    selectedSection = .planner
                }
            }
        }
    }

    private var focusSummaryCard: some View {
        summaryCard(title: strings.moduleFocus, icon: "timer") {
            if focusSession.isRunning {
                HStack(spacing: 8) {
                    Image(systemName: "bolt.fill")
                        .foregroundStyle(accentColor)
                    Text(focusSession.phase.displayTitle(for: language))
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Text(formattedTime(focusSession.remainingSeconds))
                        .font(.title3.monospacedDigit().weight(.semibold))
                }
            } else {
                Text(strings.homeFocusIdle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Text(strings.homeSessionsDone(completedFocusSessions))
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button(strings.homeStartFocus) {
                    selectedSection = .focus
                    if !focusSession.isRunning {
                        focusSession.start()
                    }
                }
            }
        }
    }

    private var notesSummaryCard: some View {
        summaryCard(title: strings.moduleNotes, icon: "note.text") {
            if notes.notes.isEmpty {
                Text(strings.homeNoNotes)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(notes.notes.prefix(3)) { note in
                        Text(note.effectiveTitle.isEmpty ? strings.notesUntitled : note.effectiveTitle)
                            .font(.subheadline)
                            .lineLimit(1)
                    }
                }
            }
            HStack {
                Text("\(notes.notes.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                Button(strings.homeOpenNotes) {
                    selectedSection = .notes
                }
            }
        }
    }

    private var materialsSummaryCard: some View {
        summaryCard(title: strings.moduleMaterials, icon: "folder") {
            Text(strings.homeMaterialsSummary(materials.folders.count))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let first = materials.folders.first {
                Text(first.name)
                    .font(.subheadline)
                    .lineLimit(1)
            }
            HStack {
                Spacer()
                Button(strings.homeOpenMaterials) {
                    selectedSection = .materials
                }
            }
        }
    }

    // MARK: - Planner

    private var plannerView: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 16) {
                pageHeader(strings.modulePlanner, subtitle: strings.appTagline)
                Picker("", selection: $plannerTab) {
                    Text(strings.plannerTabTasks).tag(PlannerTab.tasks)
                    Text(strings.plannerTabSchedule).tag(PlannerTab.schedule)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 250)
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 12)

            Divider()

            if plannerTab == .tasks {
                plannerTasksView
            } else {
                scheduleView
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var plannerTasksView: some View {
        HSplitView {
            VStack(alignment: .leading, spacing: 12) {
                List(selection: $selectedFilter) {
                    Section(planner.semesterName) {
                        HStack {
                            Label(strings.nextSevenDaysHeading, systemImage: "calendar.badge.clock")
                            Spacer()
                            Text("\(priorityTasks.count)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .tag(PlannerFilter.next7)

                        HStack {
                            Label(strings.allTasksHeading, systemImage: "tray.full")
                            Spacer()
                            Text("\(planner.tasks.count)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .tag(PlannerFilter.all)
                    }
                }
                .listStyle(.sidebar)

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(strings.progressTitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int((progress * 100).rounded()))%")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: progress)
                    Text("\(doneCount) / \(planner.tasks.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
            }
            .frame(minWidth: 190, idealWidth: 210, maxWidth: 250)

            VStack(alignment: .leading, spacing: 0) {
                addTaskForm
                    .padding(.horizontal, 22)
                    .padding(.vertical, 14)

                if let message = plannerMessage {
                    statusBanner(message, isError: plannerIsError)
                        .padding(.horizontal, 22)
                        .padding(.bottom, 10)
                }

                Divider()

                HStack(spacing: 10) {
                    Text(selectedFilter == .all ? strings.allTasksHeading : strings.nextSevenDaysHeading)
                        .font(.headline)
                    Text("\(visibleTasks.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.quaternary, in: Capsule())
                    Spacer()
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField(strings.plannerSearch, text: $plannerSearch)
                            .textFieldStyle(.plain)
                            .frame(width: 180)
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
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 6)

                if visibleTasks.isEmpty {
                    emptyState(
                        icon: !plannerSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "magnifyingglass" : (selectedFilter == .all ? "tray" : "checklist"),
                        title: !plannerSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? strings.notesNoResults : (selectedFilter == .all ? strings.emptyAllTitle : strings.emptyTitle),
                        subtitle: !plannerSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? strings.plannerSearch : (selectedFilter == .all ? strings.emptyAllSubtitle : strings.emptySubtitle)
                    )
                } else {
                    List(visibleTasks) { task in
                        TaskRow(
                            task: task,
                            language: language,
                            strings: strings,
                            canEdit: canSaveToStorage,
                            onStatusChange: { newStatus in
                                planner.setStatus(taskID: task.id, status: newStatus)
                                savePlanner()
                            },
                            onEdit: { editingTask = task },
                            onDelete: { taskPendingDeletion = task }
                        )
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 4, leading: 18, bottom: 4, trailing: 18))
                    }
                    .listStyle(.plain)
                    .animation(listAnimation, value: selectedFilter)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    // MARK: - Schedule

    private var scheduleView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeader(strings.scheduleTitle, subtitle: strings.scheduleSubtitle)

                VStack(alignment: .leading, spacing: 10) {
                    Text(editingClass == nil ? strings.scheduleAdd : strings.editButton)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)

                    HStack(alignment: .bottom, spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(strings.scheduleCourseField)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextField(strings.scheduleCoursePlaceholder, text: $classCourse)
                                .textFieldStyle(.roundedBorder)
                                .frame(minWidth: 150)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(strings.scheduleRoomField)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextField(strings.scheduleRoomPlaceholder, text: $classRoom)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 100)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(strings.scheduleWeekdayField)
                                .font(.caption)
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
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            DatePicker(strings.scheduleStartField, selection: $classStartDate, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                                .datePickerStyle(.field)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(strings.scheduleEndField)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            DatePicker(strings.scheduleEndField, selection: $classEndDate, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                                .datePickerStyle(.field)
                        }
                    }

                    HStack(alignment: .bottom, spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(strings.scheduleNoteField)
                                .font(.caption)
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
                        }
                        Button {
                            saveClass()
                        } label: {
                            Label(editingClass == nil ? strings.scheduleAdd : strings.saveButton, systemImage: editingClass == nil ? "plus" : "checkmark")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
                )

                if let message = scheduleMessage {
                    statusBanner(message, isError: scheduleIsError)
                }

                if schedule.meetings.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "calendar")
                            .font(.system(size: 28))
                            .foregroundStyle(.tertiary)
                        Text(strings.scheduleEmptyTitle)
                            .font(.headline)
                        Text(strings.scheduleEmptySubtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 36)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Weekday.mondayFirstOrder, id: \.self) { day in
                            let dayMeetings = schedule.meetings(for: day)
                            if !dayMeetings.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 6) {
                                        Text(day.displayTitle(for: language))
                                            .font(.subheadline.weight(.semibold))
                                        if day == Weekday.today() {
                                            Text(strings.homeToday)
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(accentColor)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(accentColor.opacity(0.12), in: Capsule())
                                        }
                                    }
                                    ForEach(dayMeetings) { meeting in
                                        HStack(spacing: 12) {
                                            Text(strings.scheduleTimeRange(SpogFormat.time(meeting.startMinutes), SpogFormat.time(meeting.endMinutes)))
                                                .font(.subheadline.monospacedDigit().weight(.medium))
                                                .foregroundStyle(accentColor)
                                                .frame(width: 100, alignment: .leading)
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(meeting.course)
                                                    .font(.subheadline.weight(.medium))
                                                HStack(spacing: 6) {
                                                    if !meeting.room.isEmpty {
                                                        Text(meeting.room)
                                                    }
                                                    if !meeting.note.isEmpty {
                                                        Text("· \(meeting.note)")
                                                    }
                                                }
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                            }
                                            Spacer()
                                            HStack(spacing: 2) {
                                                Button {
                                                    beginEditingClass(meeting)
                                                } label: {
                                                    Image(systemName: "pencil")
                                                        .frame(width: 24, height: 24)
                                                }
                                                .buttonStyle(.borderless)
                                                .help(strings.editButton)
                                                Button {
                                                    classPendingDeletion = meeting
                                                } label: {
                                                    Image(systemName: "trash")
                                                        .frame(width: 24, height: 24)
                                                }
                                                .buttonStyle(.borderless)
                                                .help(strings.deleteButton)
                                            }
                                            .foregroundStyle(.secondary)
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .fill(Color.primary.opacity(0.035))
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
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
        VStack(alignment: .leading, spacing: 10) {
            Text(strings.addSectionTitle)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(strings.courseField)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField(strings.coursePlaceholder, text: $course)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { addTask() }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(strings.taskField)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField(strings.taskPlaceholder, text: $title)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { addTask() }
                }
            }

            HStack(alignment: .bottom, spacing: 12) {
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
                    .frame(maxWidth: 280)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(strings.dueLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    DatePicker(strings.dueLabel, selection: $dueDate, displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                        .datePickerStyle(.field)
                }

                Spacer(minLength: 0)

                Button(action: addTask) {
                    Label(strings.addButton, systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canSaveToStorage)
            }
        }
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
        .foregroundStyle(isError ? Color.red : Color.secondary)
    }

    // MARK: - Focus

    private var focusView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                pageHeader(strings.focusTitle, subtitle: strings.focusSubtitle)

                HStack(alignment: .center, spacing: 28) {
                    VStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .stroke(Color.primary.opacity(0.08), lineWidth: 10)
                            Circle()
                                .trim(from: 0, to: focusSession.progress)
                                .stroke(accentColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .animation(reduceMotion ? nil : .linear(duration: 0.25), value: focusSession.progress)
                            VStack(spacing: 4) {
                                Text(formattedTime(focusSession.remainingSeconds))
                                    .font(.system(size: 44, weight: .semibold, design: .rounded).monospacedDigit())
                                Text(focusSession.phase.displayTitle(for: language))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(width: 220, height: 220)

                        Text(strings.focusCycle(focusSession.cycleNumber, of: focusSession.settings.cyclesBeforeLongBreak))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 10) {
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
                                .frame(minWidth: 110)
                            }
                            .buttonStyle(.borderedProminent)

                            Button(strings.focusReset) {
                                focusSession.reset()
                            }

                            Button(strings.focusSkip) {
                                focusSession.skip()
                            }
                        }

                        Text(strings.focusCompleted(completedFocusSessions))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        Divider()

                        Text(strings.focusTitle)
                            .font(.headline)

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
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: 380, alignment: .leading)
                }
                .padding(24)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
                )
            }
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(nsColor: .windowBackgroundColor))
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
        }
        _ = wasRunning
        NSSound.beep()
    }

    private func applyFocusSettings() {
        settings.focus = settings.focus.clamped()
        saveSettings()
        if !focusSession.isRunning {
            focusSession = FocusSession(settings: settings.focus)
        }
    }

    // MARK: - Notes

    private var filteredNotes: [Note] {
        notes.filtered(query: noteSearch)
    }

    private var notesView: some View {
        HSplitView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(strings.moduleNotes)
                        .font(.headline)
                    Spacer()
                    Button {
                        createNote()
                    } label: {
                        Label(strings.notesNew, systemImage: "plus")
                            .labelStyle(.iconOnly)
                    }
                    .buttonStyle(.borderless)
                    .help(strings.notesNew)
                }
                .padding(.horizontal, 12)
                .padding(.top, 14)
                .padding(.bottom, 8)

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField(strings.notesSearch, text: $noteSearch)
                        .textFieldStyle(.plain)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .padding(.horizontal, 10)
                .padding(.bottom, 8)

                if notes.notes.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "note.text")
                            .font(.system(size: 24))
                            .foregroundStyle(.tertiary)
                        Text(strings.notesEmptyTitle)
                            .font(.subheadline.weight(.medium))
                        Text(strings.notesEmptySubtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if filteredNotes.isEmpty {
                    Text(strings.notesNoResults)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(selection: $selectedNoteID) {
                        ForEach(filteredNotes) { note in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(note.effectiveTitle.isEmpty ? strings.notesUntitled : note.effectiveTitle)
                                    .font(.subheadline.weight(.medium))
                                    .lineLimit(1)
                                Text(note.body)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                Text(note.updatedAt, style: .date)
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 3)
                            .contextMenu {
                                Button(role: .destructive) {
                                    notePendingDeletion = note
                                } label: {
                                    Label(strings.deleteButton, systemImage: "trash")
                                }
                            }
                            .tag(note.id)
                        }
                    }
                    .listStyle(.sidebar)
                    .onChange(of: selectedNoteID) { newID in
                        loadSelectedNote(newID)
                    }
                }
            }
            .frame(minWidth: 200, idealWidth: 230, maxWidth: 280)

            VStack(alignment: .leading, spacing: 0) {
                if let noteID = selectedNoteID, notes.notes.contains(where: { $0.id == noteID }) {
                    HStack {
                        TextField(strings.notesTitlePlaceholder, text: $noteTitle)
                            .textFieldStyle(.plain)
                            .font(.title3.weight(.semibold))
                            .onChange(of: noteTitle) { _ in saveCurrentNote() }
                        Button {
                            if let note = notes.notes.first(where: { $0.id == noteID }) {
                                notePendingDeletion = note
                            }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                        .help(strings.deleteButton)
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 18)
                    .padding(.bottom, 10)

                    if let message = noteMessage {
                        statusBanner(message, isError: noteIsError)
                            .padding(.horizontal, 22)
                            .padding(.bottom, 6)
                    }

                    Divider()

                    TextEditor(text: $noteBody)
                        .font(.body)
                        .scrollContentBackground(.hidden)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .onChange(of: noteBody) { _ in saveCurrentNote() }
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 28))
                            .foregroundStyle(.tertiary)
                        Text(strings.notesEmptySelection)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button(strings.notesNew) {
                            createNote()
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func loadSelectedNote(_ id: UUID?) {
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
            let note = try notes.addValidated(title: "", body: "", date: Date())
            _ = note
        } catch {
            // Empty notes are not allowed; create with a placeholder title instead.
            do {
                let created = try notes.addValidated(title: strings.notesUntitled, body: "", date: Date())
                selectedNoteID = created.id
                noteTitle = created.title
                noteBody = ""
                noteIsError = false
                noteMessage = nil
                saveNotes()
            } catch {
                noteIsError = true
                noteMessage = strings.genericError(error.localizedDescription)
            }
            return
        }
        selectedNoteID = notes.notes.first?.id
        loadSelectedNote(selectedNoteID)
        saveNotes()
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
            saveNotes()
        } else {
            noteIsError = true
            noteMessage = strings.genericError(strings.notFoundError)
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
        HSplitView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(strings.moduleMaterials)
                        .font(.headline)
                    Spacer()
                    Button {
                        addMaterialFolder()
                    } label: {
                        Label(strings.materialsAddFolder, systemImage: "folder.badge.plus")
                            .labelStyle(.iconOnly)
                    }
                    .buttonStyle(.borderless)
                    .help(strings.materialsAddFolder)
                }
                .padding(.horizontal, 12)
                .padding(.top, 14)
                .padding(.bottom, 8)

                if materials.folders.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "folder")
                            .font(.system(size: 24))
                            .foregroundStyle(.tertiary)
                        Text(strings.materialsEmptyTitle)
                            .font(.subheadline.weight(.medium))
                        Text(strings.materialsEmptySubtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button(strings.materialsAddFolder) {
                            addMaterialFolder()
                        }
                        .buttonStyle(.borderedProminent)
                        .padding(.top, 4)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(selection: $selectedMaterialID) {
                        ForEach(materials.folders) { folder in
                            HStack(spacing: 8) {
                                Image(systemName: folder.category.iconName)
                                    .foregroundStyle(folder.category.tint(accent: accentColor))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(folder.name)
                                        .font(.subheadline.weight(.medium))
                                        .lineLimit(1)
                                    Text(strings.materialsCategoryBadge(folder.category))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 3)
                            .tag(folder.id)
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
                    }
                    .listStyle(.sidebar)
                    .onChange(of: selectedMaterialID) { newID in
                        loadMaterialEntries(newID)
                    }
                }
            }
            .frame(minWidth: 210, idealWidth: 240, maxWidth: 300)

            VStack(alignment: .leading, spacing: 0) {
                pageHeader(strings.materialsTitle, subtitle: strings.materialsSubtitle)
                    .padding(.horizontal, 22)
                    .padding(.top, 18)
                    .padding(.bottom, 10)

                if let message = materialMessage {
                    statusBanner(message, isError: materialIsError)
                        .padding(.horizontal, 22)
                        .padding(.bottom, 8)
                }

                Divider()

                if let folder = selectedMaterialFolder {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            Image(systemName: folder.category.iconName)
                                .foregroundStyle(folder.category.tint(accent: accentColor))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(folder.name)
                                    .font(.headline)
                                Text(folder.path)
                                    .font(.caption)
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
                            Button {
                                renameMaterialID = folder.id
                                renameMaterialName = folder.name
                            } label: {
                                Label(strings.materialsRename, systemImage: "pencil")
                                    .labelStyle(.iconOnly)
                            }
                            .help(strings.materialsRename)
                            Button {
                                materialPendingRemoval = folder
                            } label: {
                                Label(strings.materialsRemove, systemImage: "trash")
                                    .labelStyle(.iconOnly)
                            }
                            .help(strings.materialsRemove)
                        }

                        Picker(strings.materialsCategoryLabel, selection: Binding(
                            get: { folder.category },
                            set: { newCategory in setMaterialCategory(folderID: folder.id, category: newCategory) }
                        )) {
                            ForEach(MaterialCategory.allCases, id: \.self) { category in
                                Text(category.displayTitle(for: language)).tag(category)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(maxWidth: 420)

                        if let error = materialEntriesError {
                            Text(error)
                                .font(.callout)
                                .foregroundStyle(.red)
                        } else if materialEntries.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "folder")
                                    .font(.system(size: 24))
                                    .foregroundStyle(.tertiary)
                                Text(FileManager.default.fileExists(atPath: folder.path) ? strings.materialsEmptyFolder : strings.materialsMissingFolder)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            HStack {
                                Text(strings.materialsItemsCount(materialEntries.count))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                Spacer()
                            }
                            List(materialEntries) { entry in
                                HStack(spacing: 8) {
                                    Image(systemName: entry.isDirectory ? "folder.fill" : "doc")
                                        .foregroundStyle(entry.isDirectory ? accentColor : Color.secondary)
                                    Text(entry.name)
                                        .font(.subheadline)
                                        .lineLimit(1)
                                    Spacer()
                                }
                                .contentShape(Rectangle())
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
                            .listStyle(.plain)
                        }
                    }
                    .padding(22)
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
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            loadMaterialEntries(selectedMaterialID)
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
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            )
            let entries = try urls.map { child -> MaterialEntry in
                let values = try child.resourceValues(forKeys: [.isDirectoryKey])
                return MaterialEntry(url: child, isDirectory: values.isDirectory ?? false)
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
                    VStack(alignment: .leading, spacing: 6) {
                        Label(strings.guideTip1, systemImage: "keyboard")
                        Label(strings.guideTip2, systemImage: "folder.badge.plus")
                        Label(strings.guideTip3, systemImage: "clock")
                        Label(strings.guideTip4, systemImage: "power")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(28)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(nsColor: .windowBackgroundColor))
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
                        Toggle(isOn: Binding(
                            get: { settings.isEnabled(module) },
                            set: { setModule(module, enabled: $0) }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(module.displayTitle(for: language))
                                    .font(.subheadline.weight(.medium))
                                Text(strings.moduleDescription(module))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .toggleStyle(.switch)
                        if module != AppModule.allCases.last {
                            Divider()
                        }
                    }
                }

                settingsCard(title: strings.settingsAppearance) {
                    Picker(strings.settingsAppearance, selection: Binding(
                        get: { settings.appearance },
                        set: { settings.appearance = $0; saveSettings() }
                    )) {
                        ForEach(AppearanceMode.allCases, id: \.self) { mode in
                            Text(mode.displayTitle(for: language)).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                settingsCard(title: strings.settingsPalette) {
                    HStack(spacing: 10) {
                        ForEach(AccentPalette.allCases, id: \.self) { palette in
                            Button {
                                settings.accentPalette = palette
                                saveSettings()
                            } label: {
                                VStack(spacing: 6) {
                                    Circle()
                                        .fill(palette.color)
                                        .frame(width: 26, height: 26)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(Color.primary.opacity(settings.accentPalette == palette ? 0.8 : 0), lineWidth: 2)
                                                .padding(-3)
                                        )
                                    Text(palette.displayTitle(for: language))
                                        .font(.caption2)
                                        .foregroundStyle(settings.accentPalette == palette ? .primary : .secondary)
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
                    Text(strings.settingsLanguageHint)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                settingsCard(title: strings.settingsData) {
                    Text(strings.settingsDataHint)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        Button(strings.settingsExport) {
                            exportPlanner()
                        }
                        Button(strings.settingsExportBackup) {
                            exportBackup()
                        }
                        Button(strings.settingsImportBackup) {
                            chooseImportBackup()
                        }
                        Button(strings.settingsOpenFolder) {
                            openDataFolder()
                        }
                        Spacer()
                        Button(role: .destructive) {
                            confirmDeleteAll = true
                        } label: {
                            Text(strings.settingsDeleteAll)
                        }
                    }
                }
            }
            .padding(28)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func settingsCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }

    private func setModule(_ module: AppModule, enabled: Bool) {
        settings.setModule(module, enabled: enabled)
        saveSettings()
        if !enabled {
            if selectedSection == .planner && module == .planner { selectedSection = .home }
            if selectedSection == .focus && module == .focus { selectedSection = .home }
            if selectedSection == .notes && module == .notes { selectedSection = .home }
            if selectedSection == .materials && module == .materials { selectedSection = .home }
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

    private func saveSettings() {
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

    private func exportBackup() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = SpogBackupStore.suggestedFileName()
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let backup = SpogBackup(planner: planner, schedule: schedule)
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
        planner = backup.planner
        schedule = backup.schedule
        selectedFilter = .next7
        plannerSearch = ""
        savePlanner()
        saveSchedule()
        settingsIsError = false
        settingsMessage = strings.settingsImported(tasks: planner.tasks.count, classes: schedule.meetings.count)
    }

    private func deleteAllData() {
        let manager = FileManager.default
        do {
            for url in [plannerURL, notesURL, materialsURL, settingsURL, scheduleURL] {
                if manager.fileExists(atPath: url.path) {
                    try manager.removeItem(at: url)
                }
            }
            planner = SemesterPlanner(semesterName: strings.defaultSemester)
            schedule = ClassSchedule()
            resetClassForm()
            scheduleMessage = nil
            notes = NotesCollection()
            materials = MaterialsLibrary()
            settings = AppSettings()
            focusSession = FocusSession(settings: settings.focus)
            completedFocusSessions = 0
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
    let onStatusChange: (TaskStatus) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    @State private var isHovering = false

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: task.kind.iconName)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(task.kind.tint)
                .frame(width: 28, height: 28)
                .background(task.kind.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 7, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(task.course)
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                    Text(task.kind.displayTitle(for: language))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(task.title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(SpogFormat.dateTime(task.dueDate))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 8)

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
                    .font(.caption.weight(.medium))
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
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isHovering ? Color.primary.opacity(0.045) : Color.clear)
        )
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
        switch self {
        case .exam: return .orange
        case .test: return .blue
        case .coursework: return .purple
        }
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
        case .pending: return .orange
        case .inProgress: return .blue
        case .done: return .green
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
        switch self {
        case .submission: return accent
        case .theory: return .purple
        case .other: return .secondary
        }
    }
}

#else
@main
struct SpogMacAppStub {
    static func main() {}
}
#endif
