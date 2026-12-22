import Foundation
#if canImport(SwiftUI)
import SwiftUI
import SpogMacCore

private enum PlannerFilter: Hashable {
    case next7
    case all
}

@main
struct SpogMacApp: App {
    @State private var planner: SemesterPlanner
    @State private var course = ""
    @State private var title = ""
    @State private var kind: AssessmentKind = .exam
    @State private var dueDate = Date()
    @State private var selectedFilter: PlannerFilter? = .next7
    @State private var statusMessage: String?
    @State private var isError = false
    @State private var editingTask: StudyTask?
    @State private var taskPendingDeletion: StudyTask?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let canSaveToStorage: Bool
    private let language: AppLanguage
    private let strings: PlannerStrings

    private let storageURL: URL

    private var listAnimation: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.2)
    }

    private var showAllTasks: Bool {
        selectedFilter == .all
    }

    init() {
        let language = AppLanguage.current
        let strings = PlannerStrings(language: language)
        self.language = language
        self.strings = strings
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let url = appSupport.appendingPathComponent("SpogMac/planner.json")
        self.storageURL = url
        let loaded = SemesterPlannerStore.loadResult(from: url, locale: Locale.current)
        _planner = State(initialValue: loaded.planner)
        _statusMessage = State(initialValue: loaded.warning)
        _isError = State(initialValue: loaded.warning != nil)
        self.canSaveToStorage = loaded.canOverwriteStorage
    }

    private var priorityTasks: [StudyTask] {
        planner.priorityTasks(from: Date())
    }

    private var visibleTasks: [StudyTask] {
        showAllTasks ? planner.tasks.sorted { $0.dueDate < $1.dueDate } : priorityTasks
    }

    private var doneCount: Int {
        planner.tasks.filter { $0.status == .done }.count
    }

    private var progress: Double {
        guard !planner.tasks.isEmpty else { return 0 }
        return Double(doneCount) / Double(planner.tasks.count)
    }

    var body: some Scene {
        WindowGroup(strings.windowTitle) {
            NavigationSplitView {
                sidebar
                    .navigationSplitViewColumnWidth(min: 215, ideal: 235)
            } detail: {
                detail
            }
            .navigationSplitViewStyle(.balanced)
            .frame(minWidth: 860, minHeight: 560)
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
        }
        .defaultSize(width: 1000, height: 660)
        .defaultPosition(.center)
        .windowResizability(.contentMinSize)
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: $selectedFilter) {
                Section(planner.semesterName) {
                    HStack(spacing: 8) {
                        Label(strings.nextSevenDaysHeading, systemImage: "calendar.badge.clock")
                        Spacer()
                        Text("\(priorityTasks.count)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .tag(PlannerFilter.next7)

                    HStack(spacing: 8) {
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
                    .progressViewStyle(.linear)
                HStack {
                    Text("\(doneCount) / \(planner.tasks.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.tertiary)
                    Spacer()
                    Text(strings.appTagline)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }

    // MARK: - Detail

    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 24)
                .padding(.top, 18)
                .padding(.bottom, 14)

            Divider()

            addTaskForm
                .padding(.horizontal, 24)
                .padding(.vertical, 16)

            if let statusMessage {
                HStack(spacing: 8) {
                    Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    Text(statusMessage)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                }
                .font(.callout)
                .foregroundStyle(isError ? Color.red : Color.secondary)
                .padding(.horizontal, 24)
                .padding(.bottom, 10)
                .transition(.opacity)
            }

            Divider()

            HStack {
                Text(showAllTasks ? strings.allTasksHeading : strings.nextSevenDaysHeading)
                    .font(.headline)
                Text("\(visibleTasks.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.quaternary, in: Capsule())
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 14)
            .padding(.bottom, 8)

            if visibleTasks.isEmpty {
                emptyState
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
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                }
                .listStyle(.plain)
                .animation(listAnimation, value: selectedFilter)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(planner.semesterName)
                    .font(.title2.weight(.semibold))
                Text(strings.appTagline)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(Date(), style: .date)
                .font(.subheadline)
                .foregroundStyle(.secondary)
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
                    DatePicker(strings.dueLabel, selection: $dueDate, displayedComponents: .date)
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

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: showAllTasks ? "tray" : "checklist")
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(.tertiary)
            Text(showAllTasks ? strings.emptyAllTitle : strings.emptyTitle)
                .font(.headline)
            Text(showAllTasks ? strings.emptyAllSubtitle : strings.emptySubtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 40)
    }

    // MARK: - Actions

    private func addTask() {
        let task = StudyTask(course: course, title: title, kind: kind, dueDate: dueDate)
        do {
            try planner.addTaskValidated(task)
            withAnimation(listAnimation) {
                isError = false
                statusMessage = strings.addedMessage(course: task.course, title: task.title)
                title = ""
                savePlanner()
            }
        } catch AddTaskError.emptyCourse {
            isError = true
            statusMessage = strings.emptyCourseError
        } catch AddTaskError.emptyTitle {
            isError = true
            statusMessage = strings.emptyTitleError
        } catch AddTaskError.duplicate {
            isError = true
            statusMessage = strings.duplicateError
        } catch {
            isError = true
            statusMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func updateTask(_ task: StudyTask) {
        do {
            try planner.updateTaskValidated(task)
            withAnimation(listAnimation) {
                isError = false
                statusMessage = strings.updatedMessage(course: task.course, title: task.title)
                savePlanner()
            }
        } catch AddTaskError.emptyCourse {
            isError = true
            statusMessage = strings.emptyCourseError
        } catch AddTaskError.emptyTitle {
            isError = true
            statusMessage = strings.emptyTitleError
        } catch AddTaskError.duplicate {
            isError = true
            statusMessage = strings.duplicateError
        } catch AddTaskError.notFound {
            isError = true
            statusMessage = strings.notFoundError
        } catch {
            isError = true
            statusMessage = strings.genericError(error.localizedDescription)
        }
    }

    private func deleteTask(_ task: StudyTask) {
        guard planner.removeTask(taskID: task.id) else {
            isError = true
            statusMessage = strings.notFoundError
            return
        }
        withAnimation(listAnimation) {
            isError = false
            statusMessage = strings.deletedMessage(course: task.course, title: task.title)
            savePlanner()
        }
    }

    private func savePlanner() {
        guard canSaveToStorage else {
            isError = true
            statusMessage = strings.saveBlockedError
            return
        }
        do {
            try SemesterPlannerStore.save(planner, to: storageURL)
        } catch {
            isError = true
            statusMessage = strings.saveFailedError(error.localizedDescription)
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
                Text(task.dueDate, style: .date)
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
        .padding(.vertical, 4)
        .contentShape(Rectangle())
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
                DatePicker(strings.dueLabel, selection: $dueDate, displayedComponents: .date)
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

#else
@main
struct SpogMacAppStub {
    static func main() {}
}
#endif
