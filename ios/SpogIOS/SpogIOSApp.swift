import SwiftUI
import UniformTypeIdentifiers

// The shared planner, timetable, backup, and localization code from
// Sources/SpogMacCore is compiled directly into this target.

@main
struct SpogIOSApp: App {
    @StateObject private var store = IOSPlannerStore()

    var body: some Scene {
        WindowGroup {
            IOSRootView()
                .environmentObject(store)
                .tint(.blue)
        }
    }
}

// MARK: - Storage

@MainActor
final class IOSPlannerStore: ObservableObject {
    @Published private(set) var planner: SemesterPlanner
    @Published private(set) var schedule: ClassSchedule
    @Published var warning: String?

    private let directory: URL
    private var plannerURL: URL { directory.appendingPathComponent("planner.json") }
    private var scheduleURL: URL { directory.appendingPathComponent("schedule.json") }

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("SpogIOS", isDirectory: true)
        directory = dir
        let loaded = SemesterPlannerStore.loadResult(from: dir.appendingPathComponent("planner.json"), locale: .current)
        planner = loaded.planner
        schedule = ScheduleStore.load(from: dir.appendingPathComponent("schedule.json"))
        warning = loaded.warning
    }

    var todayTasks: [StudyTask] { planner.tasks(on: Date()) }
    var upcomingTasks: [StudyTask] { planner.priorityTasks(from: Date()) }
    var allActiveTasks: [StudyTask] {
        planner.tasks
            .filter { $0.status != .done }
            .sorted { $0.dueDate < $1.dueDate }
    }
    var doneCount: Int { planner.tasks.filter { $0.status == .done }.count }
    var todayClasses: [ClassMeeting] { schedule.meetings(on: Date()) }

    func addTask(course: String, title: String, kind: AssessmentKind, dueDate: Date, status: TaskStatus = .pending) -> AddTaskError? {
        do {
            try planner.addTaskValidated(StudyTask(course: course, title: title, kind: kind, dueDate: dueDate, status: status))
            savePlanner()
            return nil
        } catch let error as AddTaskError {
            return error
        } catch {
            return nil
        }
    }

    func setStatus(taskID: UUID, status: TaskStatus) {
        planner.setStatus(taskID: taskID, status: status)
        savePlanner()
    }

    func removeTask(_ task: StudyTask) {
        _ = planner.removeTask(taskID: task.id)
        savePlanner()
    }

    func importBackup(_ backup: SpogBackup) {
        planner = backup.planner
        schedule = backup.schedule
        savePlanner()
        saveSchedule()
    }

    func exportData() -> Data {
        let backup = SpogBackup(planner: planner, schedule: schedule)
        return (try? SpogBackupStore.data(for: backup)) ?? Data()
    }

    private func savePlanner() {
        do {
            try SemesterPlannerStore.save(planner, to: plannerURL)
            warning = nil
        } catch {
            warning = error.localizedDescription
        }
    }

    private func saveSchedule() {
        try? ScheduleStore.save(schedule, to: scheduleURL)
    }
}

// MARK: - Root

private struct IOSRootView: View {
    @EnvironmentObject private var store: IOSPlannerStore
    private let language = AppLanguage.current
    private let strings = PlannerStrings(language: AppLanguage.current)

    var body: some View {
        TabView {
            TodayTab()
                .tabItem { Label(strings.iosTabToday, systemImage: "sun.max") }

            TasksTab()
                .tabItem { Label(strings.iosTabTasks, systemImage: "checklist") }

            TimetableTab()
                .tabItem { Label(strings.iosTabTimetable, systemImage: "calendar") }

            MoreTab()
                .tabItem { Label(strings.iosTabMore, systemImage: "ellipsis.circle") }
        }
        .environment(\.locale, Locale.current)
        .onAppear {
            if let warning = store.warning {
                // Surface storage problems without blocking the UI.
                print("Spog storage warning: \(warning)")
            }
        }
    }
}

// MARK: - Today

private struct TodayTab: View {
    @EnvironmentObject private var store: IOSPlannerStore
    @State private var showingAdd = false
    private let language = AppLanguage.current
    private let strings = PlannerStrings(language: AppLanguage.current)

    var body: some View {
        NavigationStack {
            List {
                if !store.todayTasks.isEmpty {
                    Section(strings.homeTasksToday) {
                        ForEach(store.todayTasks) { task in
                            IOSTaskRow(task: task, language: language, strings: strings)
                        }
                    }
                }

                if !store.todayClasses.isEmpty {
                    Section(strings.homeClassesToday) {
                        ForEach(store.todayClasses) { meeting in
                            IOSClassRow(meeting: meeting, highlight: strings.scheduleTimeRange(
                                SpogFormat.time(meeting.startMinutes),
                                SpogFormat.time(meeting.endMinutes)
                            ))
                        }
                    }
                }

                Section(strings.homeWeek) {
                    if store.upcomingTasks.isEmpty {
                        Text(strings.homeNoUpcoming)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(store.upcomingTasks) { task in
                            IOSTaskRow(task: task, language: language, strings: strings)
                        }
                    }
                }

                if store.todayTasks.isEmpty && store.todayClasses.isEmpty {
                    Section {
                        Text(strings.homeNoToday)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(strings.iosTabToday)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel(strings.iosAddTask)
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddTaskSheet()
            }
        }
    }
}

// MARK: - Tasks

private struct TasksTab: View {
    @EnvironmentObject private var store: IOSPlannerStore
    @State private var showingAdd = false
    @State private var search = ""
    private let language = AppLanguage.current
    private let strings = PlannerStrings(language: AppLanguage.current)

    private var filtered: [StudyTask] {
        let base = store.planner.tasks.sorted { $0.dueDate < $1.dueDate }
        guard !search.isEmpty else { return base }
        return base.filter {
            $0.course.localizedCaseInsensitiveContains(search) ||
            $0.title.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if filtered.isEmpty {
                    Text(strings.iosNoTasks)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(filtered) { task in
                        IOSTaskRow(task: task, language: language, strings: strings)
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                Button {
                                    store.setStatus(taskID: task.id, status: task.status == .done ? .pending : .done)
                                } label: {
                                    Label(
                                        task.status == .done ? strings.statusPending : strings.statusDone,
                                        systemImage: task.status == .done ? "arrow.uturn.backward" : "checkmark"
                                    )
                                }
                                .tint(.green)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    store.removeTask(task)
                                } label: {
                                    Label(strings.deleteButton, systemImage: "trash")
                                }
                            }
                            .contextMenu {
                                ForEach(TaskStatus.allCases, id: \.self) { status in
                                    Button {
                                        store.setStatus(taskID: task.id, status: status)
                                    } label: {
                                        Label(status.displayTitle(for: language), systemImage: status.iconName)
                                    }
                                }
                                Button(role: .destructive) {
                                    store.removeTask(task)
                                } label: {
                                    Label(strings.deleteButton, systemImage: "trash")
                                }
                            }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .searchable(text: $search, prompt: strings.plannerSearch)
            .navigationTitle(strings.iosTabTasks)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel(strings.iosAddTask)
                }
                ToolbarItem(placement: .topBarLeading) {
                    Text("\(store.doneCount) / \(store.planner.tasks.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddTaskSheet()
            }
        }
    }
}

// MARK: - Timetable

private struct TimetableTab: View {
    private let language = AppLanguage.current
    private let strings = PlannerStrings(language: AppLanguage.current)
    @EnvironmentObject private var store: IOSPlannerStore

    var body: some View {
        NavigationStack {
            List {
                ForEach(Weekday.mondayFirstOrder, id: \.self) { day in
                    let meetings = store.schedule.meetings(for: day)
                    if !meetings.isEmpty {
                        Section {
                            ForEach(meetings) { meeting in
                                IOSClassRow(meeting: meeting, highlight: strings.scheduleTimeRange(
                                    SpogFormat.time(meeting.startMinutes),
                                    SpogFormat.time(meeting.endMinutes)
                                ))
                            }
                        } header: {
                            HStack {
                                Text(day.displayTitle(for: language))
                                if day == Weekday.today() {
                                    Text(strings.homeToday)
                                        .font(.caption2)
                                        .foregroundStyle(.tint)
                                }
                            }
                        }
                    }
                }

                if store.schedule.meetings.isEmpty {
                    Text(strings.scheduleEmptySubtitle)
                        .foregroundStyle(.secondary)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(strings.iosTabTimetable)
        }
    }
}

// MARK: - More

private struct MoreTab: View {
    @EnvironmentObject private var store: IOSPlannerStore
    @State private var showingImporter = false
    @State private var showingExporter = false
    @State private var pendingBackup: SpogBackup?
    @State private var message: String?
    @State private var isError = false
    @State private var exportDocument = BackupDocument()
    private let strings = PlannerStrings(language: AppLanguage.current)

    var body: some View {
        NavigationStack {
            List {
                Section(strings.iosSync) {
                    Text(strings.iosSyncHint)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button(strings.iosExport) {
                        exportDocument = BackupDocument(data: store.exportData())
                        showingExporter = true
                    }
                    Button(strings.iosImport) {
                        showingImporter = true
                    }
                }

                Section(strings.iosAbout) {
                    Text(strings.iosAboutText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text(strings.iosFocusOnMac)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let message {
                    Section {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(isError ? Color.red : Color.secondary)
                    }
                }
            }
            .navigationTitle(strings.iosTabMore)
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json]) { result in
                handleImport(result)
            }
            .fileExporter(
                isPresented: $showingExporter,
                document: exportDocument,
                contentType: .json,
                defaultFilename: SpogBackupStore.suggestedFileName()
            ) { result in
                switch result {
                case .success:
                    message = strings.settingsExportedBackup
                    isError = false
                case .failure(let error):
                    message = strings.settingsExportFailed(error.localizedDescription)
                    isError = true
                }
            }
            .alert(
                strings.iosImportConfirmTitle,
                isPresented: Binding(
                    get: { pendingBackup != nil },
                    set: { if !$0 { pendingBackup = nil } }
                ),
                presenting: pendingBackup
            ) { backup in
                Button(strings.iosImport, role: .destructive) {
                    store.importBackup(backup)
                    pendingBackup = nil
                    isError = false
                    message = strings.settingsImported(tasks: backup.planner.tasks.count, classes: backup.schedule.meetings.count)
                }
                Button(strings.cancelButton, role: .cancel) {
                    pendingBackup = nil
                }
            } message: { _ in
                Text(strings.iosImportConfirmMessage)
            }
        }
    }

    private func handleImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                pendingBackup = try SpogBackupStore.backup(from: data)
            } catch {
                message = strings.settingsImportFailed(error.localizedDescription)
                isError = true
            }
        case .failure(let error):
            message = strings.settingsImportFailed(error.localizedDescription)
            isError = true
        }
    }
}

// MARK: - Rows

private struct IOSTaskRow: View {
    let task: StudyTask
    let language: AppLanguage
    let strings: PlannerStrings
    @EnvironmentObject private var store: IOSPlannerStore

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: task.kind.iconName)
                .font(.callout)
                .foregroundStyle(task.kind.tint)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 2) {
                Text(task.course)
                    .font(.subheadline.weight(.semibold))
                Text(task.title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    Text(SpogFormat.dateTime(task.dueDate))
                    Text("·")
                    Text(task.kind.displayTitle(for: language))
                    if task.status == .done {
                        Text("·")
                        Text(strings.statusDone)
                            .foregroundStyle(.green)
                    }
                }
                .font(.caption)
                .foregroundStyle(task.dueDate < Date() && task.status != .done ? .red : .secondary)
            }

            Spacer(minLength: 6)

            Menu {
                ForEach(TaskStatus.allCases, id: \.self) { status in
                    Button {
                        store.setStatus(taskID: task.id, status: status)
                    } label: {
                        Label(status.displayTitle(for: language), systemImage: status.iconName)
                    }
                }
            } label: {
                Image(systemName: task.status.iconName)
                    .foregroundStyle(task.status.tint)
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 2)
    }
}

private struct IOSClassRow: View {
    let meeting: ClassMeeting
    let highlight: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(highlight)
                .font(.subheadline.monospacedDigit().weight(.medium))
                .foregroundStyle(.tint)
                .frame(width: 96, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(meeting.course)
                    .font(.subheadline.weight(.semibold))
                if !meeting.room.isEmpty || !meeting.note.isEmpty {
                    Text([meeting.room, meeting.note].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Add task

private struct AddTaskSheet: View {
    @EnvironmentObject private var store: IOSPlannerStore
    @Environment(\.dismiss) private var dismiss
    @State private var course = ""
    @State private var title = ""
    @State private var kind: AssessmentKind = .exam
    @State private var dueDate = Date()
    @State private var errorMessage: String?
    private let language = AppLanguage.current
    private let strings = PlannerStrings(language: AppLanguage.current)

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(strings.courseField, text: $course)
                    TextField(strings.taskField, text: $title)
                }
                Section {
                    Picker(strings.typePicker, selection: $kind) {
                        ForEach(AssessmentKind.allCases, id: \.self) { item in
                            Text(item.displayTitle(for: language)).tag(item)
                        }
                    }
                    DatePicker(strings.dueLabel, selection: $dueDate, displayedComponents: [.date, .hourAndMinute])
                }
                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(strings.iosAddTask)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(strings.cancelButton) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(strings.saveButton) { save() }
                        .disabled(course.trimmingCharacters(in: .whitespaces).isEmpty || title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func save() {
        if let error = store.addTask(course: course, title: title, kind: kind, dueDate: dueDate) {
            switch error {
            case .emptyCourse: errorMessage = strings.emptyCourseError
            case .emptyTitle: errorMessage = strings.emptyTitleError
            case .duplicate: errorMessage = strings.duplicateError
            case .notFound: errorMessage = strings.notFoundError
            }
            return
        }
        dismiss()
    }
}

// MARK: - Backup document

private struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - Formatting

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

// MARK: - Styling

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
